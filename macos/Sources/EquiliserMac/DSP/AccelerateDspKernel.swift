import Accelerate
import Foundation

/// Pre-EQ, pink-noise-compensated perceptual audio features for Smart Auto Preset classification.
/// Measured BEFORE EQ is applied so active presets (like Sub-Bass Boost) never bias detection.
public struct PreEqAudioFeatures: Equatable {
    public let sub: Float       // 28 - 85 Hz perceptual share
    public let midBass: Float   // 85 - 240 Hz perceptual share
    public let vocal: Float     // 240 - 2400 Hz perceptual share
    public let presence: Float  // 2400 - 6000 Hz perceptual share
    public let air: Float       // 6000 - 16000 Hz perceptual share
    public let rms: Float       // Normalized perceptual loudness (0...1)
    public let crest: Float     // Transient / beat punch factor (0...1)
    public let centroid: Float  // Spectral brightness (0...1)
    public let isActive: Bool
}

/// Lock-guarded, zero-allocation realtime Apple Silicon `Accelerate` (`vDSP`) 64-bit Audio DSP Kernel.
///
/// Signal Chain on Apple M-Series (`arm64` NEON/AMX):
/// 1. Headroom-compensated Preamp (`effectivePreampDb`)
/// 2. 11-Section 64-bit `vDSP_biquadD` Cascade (`<90 Hz` Sub-Bass Shelf + 10 Parametric RBJ Peaking Bands)
/// 3. 4-Band-inspired Soft-Knee Dynamic Contour (`mbcEnabled`)
/// 4. Phase-Coherent Mid/Side Stereo Soundstage Widener (`virtualizerPercent`)
/// 5. Stereo-Linked `-0.1 dBFS` (`0.98855`) Fast-Attack Brickwall Peak Limiter (`limiterEnabled`)
/// 6. 1024-Point Hann-Windowed `vDSP_DFT` Spectrum & Waveform Analyzer for ProMotion 60/120Hz UI
public final class AccelerateDspKernel {

    private static let sectionCount = 11 // 1 Sub-Bass Low-Shelf + 10 ISO Peaking Bands
    private static let autoEqSectionCount = 10 // 10-band AutoEQ Headphone Calibration in series before creative EQ
    private static let fftLength = 512   // 512-pt DFT halves Apple Silicon FFT energy while preserving smooth 32-bin visuals
    private static let maxFrames = 4096
    private static let lookaheadFrames = 64 // ~1.33 ms @ 48 kHz transparent lookahead limiter buffer
    private static let lookaheadMask = lookaheadFrames - 1
    private static let binauralDelayCapacity = 2048 // ~42 ms @ 48 kHz for HRTF crossfeed & room reflections
    private static let binauralDelayMask = binauralDelayCapacity - 1

    private let lock = NSLock()

    private var sampleRate: Double = 48000.0
    private var config: PersistedDspConfig = PersistedDspConfig()
    private var outputGainMultiplier: Double = 1.0

    private var autoEqSetup: vDSP_biquad_SetupD?
    private var autoEqDelayLeft = [Double](repeating: 0.0, count: 2 * autoEqSectionCount + 2)
    private var autoEqDelayRight = [Double](repeating: 0.0, count: 2 * autoEqSectionCount + 2)

    private var biquadSetup: vDSP_biquad_SetupD?
    private var delayLeft = [Double](repeating: 0.0, count: 2 * sectionCount + 2)
    private var delayRight = [Double](repeating: 0.0, count: 2 * sectionCount + 2)

    private var leftDoubleIn = [Double](repeating: 0.0, count: maxFrames)
    private var rightDoubleIn = [Double](repeating: 0.0, count: maxFrames)
    private var leftDoubleOut = [Double](repeating: 0.0, count: maxFrames)
    private var rightDoubleOut = [Double](repeating: 0.0, count: maxFrames)

    private var linearPreamp: Double = 1.0
    private var stereoWidthFactor: Double = 1.0
    private var orbitPhaseRad: Double = 0.0
    private var limiterEnvelope: Double = 1.0
    private var compressorEnvelope: Double = 0.0
    private var nightModeEnvelope: Double = 0.0
    private var lookaheadLeft = [Double](repeating: 0.0, count: lookaheadFrames)
    private var lookaheadRight = [Double](repeating: 0.0, count: lookaheadFrames)
    private var lookaheadWriteIdx: Int = 0
    private var consecutiveSilentFrames: Int = 0
    private var cachedAttackCoeff: Double = 0.979
    private var cachedReleaseCoeff: Double = 0.9996
    private var cachedCompAttack: Double = 0.997
    private var cachedCompRelease: Double = 0.99978
    private var cachedNightAttack: Double = 0.996
    private var cachedNightRelease: Double = 0.99985

    // Boom 3D Binaural Virtual Surround & Psychoacoustic Exciter state (zero-allocation)
    private var binauralDelayL = [Double](repeating: 0.0, count: binauralDelayCapacity)
    private var binauralDelayR = [Double](repeating: 0.0, count: binauralDelayCapacity)
    private var binauralWriteIdx: Int = 0
    private var crossfeedLpL: Double = 0.0
    private var crossfeedLpR: Double = 0.0
    private var subLpL: Double = 0.0
    private var subLpR: Double = 0.0
    private var subHpPrevInL: Double = 0.0
    private var subHpPrevOutL: Double = 0.0
    private var subHpPrevInR: Double = 0.0
    private var subHpPrevOutR: Double = 0.0
    private var fidelityHpPrevInL: Double = 0.0
    private var fidelityHpPrevOutL: Double = 0.0
    private var fidelityHpPrevInR: Double = 0.0
    private var fidelityHpPrevOutR: Double = 0.0

    // FFT & Visualizer Ring Buffer
    private let dftRealSetup: vDSP_DFT_Setup?
    private var hannWindow = [Float](repeating: 0.0, count: fftLength)
    private var monoRing = [Float](repeating: 0.0, count: fftLength)
    private var ringWriteIndex: Int = 0
    private var preEqMonoRing = [Float](repeating: 0.0, count: fftLength)
    private var preEqWriteIndex: Int = 0
    private var preEqRmsEma: Float = 0.0
    private var preEqPeakEma: Float = 0.0
    private var fftWindowed = [Float](repeating: 0.0, count: fftLength)
    private var fftImagZero = [Float](repeating: 0.0, count: fftLength)
    private var fftOutReal = [Float](repeating: 0.0, count: fftLength)
    private var fftOutImag = [Float](repeating: 0.0, count: fftLength)

    private let logBinEdges: [Double]
    private var smoothBins = [Float](repeating: 0.0, count: DspConstants.visualizerBinCount)
    private var peakHoldBins = [Float](repeating: 0.0, count: DspConstants.visualizerBinCount)
    private var smoothWave = [Float](repeating: 0.0, count: DspConstants.visualizerWavePoints)
    private var smoothBass: Float = 0.0
    private var smoothVocal: Float = 0.0
    private var smoothHigh: Float = 0.0
    private var phaseAccumulator: Float = 0.0
    private var lastActiveAudioTimestamp: TimeInterval = 0.0

    public init(sampleRate: Double = 48000.0) {
        self.sampleRate = max(sampleRate, 8000.0)
        self.dftRealSetup = vDSP_DFT_zop_CreateSetup(
            nil,
            vDSP_Length(Self.fftLength),
            .FORWARD
        )
        vDSP_hann_window(&hannWindow, vDSP_Length(Self.fftLength), Int32(vDSP_HANN_NORM))

        let lnMin = log(24.0)
        let lnMax = log(17500.0)
        self.logBinEdges = (0...DspConstants.visualizerBinCount).map { idx in
            let t = Double(idx) / Double(DspConstants.visualizerBinCount)
            return exp(lnMin + t * (lnMax - lnMin))
        }

        rebuildFilterSetupLocked()
        updateDynamicsCoeffsLocked()
    }

    private func updateDynamicsCoeffsLocked() {
        cachedAttackCoeff = exp(-1.0 / (0.001 * sampleRate))
        cachedReleaseCoeff = exp(-1.0 / (0.060 * sampleRate))
        cachedCompAttack = exp(-1.0 / (0.008 * sampleRate))
        cachedCompRelease = exp(-1.0 / (0.095 * sampleRate))
        cachedNightAttack = exp(-1.0 / (0.006 * sampleRate))
        cachedNightRelease = exp(-1.0 / (0.140 * sampleRate))
    }

    deinit {
        if let autoSetup = autoEqSetup {
            vDSP_biquad_DestroySetupD(autoSetup)
        }
        if let setup = biquadSetup {
            vDSP_biquad_DestroySetupD(setup)
        }
        if let dft = dftRealSetup {
            vDSP_DFT_DestroySetup(dft)
        }
    }

    public func setOutputGainMultiplier(_ multiplier: Double) {
        lock.lock()
        outputGainMultiplier = min(max(multiplier, 0.0), 2.0)
        lock.unlock()
    }

    public func updateConfig(_ newConfig: PersistedDspConfig, sampleRate newRate: Double? = nil) {
        lock.lock()
        defer { lock.unlock() }

        let rateChanged: Bool
        if let nr = newRate, abs(nr - sampleRate) > 1.0 {
            sampleRate = max(nr, 8000.0)
            rateChanged = true
        } else {
            rateChanged = false
        }
        updateDynamicsCoeffsLocked()

        let autoEqChanged = rateChanged || config.autoEqProfileId != newConfig.autoEqProfileId
        let filtersChanged = rateChanged ||
            config.bands != newConfig.bands ||
            abs(config.bassBoostPercent - newConfig.bassBoostPercent) > 0.05 ||
            config.stageMode != newConfig.stageMode

        config = newConfig

        var effDb = BiquadTransferMath.effectivePreampDb(
            manualPreampDb: newConfig.preampDb,
            autoPreamp: newConfig.autoPreamp,
            bands: newConfig.bands,
            bassBoostPercent: newConfig.bassBoostPercent
        )
        if let autoProfile = AutoEqDatabase.profile(forId: newConfig.autoEqProfileId), newConfig.autoPreamp {
            let maxAutoBoost = autoProfile.bandGainsDb.max() ?? 0.0
            if maxAutoBoost > 0.2 {
                effDb -= min(6.0, maxAutoBoost * 0.45)
            }
        }
        linearPreamp = pow(10.0, effDb / 20.0)
        // 0% -> 1.0x normal stereo; 100% -> 1.85x holographic M/S soundstage width
        stereoWidthFactor = 1.0 + (min(max(newConfig.virtualizerPercent, 0.0), 100.0) / 100.0) * 0.85

        if autoEqChanged {
            rebuildAutoEqSetupLocked()
        }
        if filtersChanged {
            rebuildFilterSetupLocked()
        }
    }

    private func rebuildAutoEqSetupLocked() {
        if let old = autoEqSetup {
            vDSP_biquad_DestroySetupD(old)
            autoEqSetup = nil
        }
        guard let profile = AutoEqDatabase.profile(forId: config.autoEqProfileId) else {
            return
        }
        var flatCoeffs = [Double]()
        flatCoeffs.reserveCapacity(5 * Self.autoEqSectionCount)
        for i in 0..<Self.autoEqSectionCount {
            let gain = i < profile.bandGainsDb.count ? profile.bandGainsDb[i] : 0.0
            let freq = DspConstants.isoFrequencies[i]
            let section = BiquadTransferMath.peakingSection(
                centerHz: freq,
                gainDb: gain,
                qFactor: DspConstants.defaultQFactor,
                sampleRate: sampleRate
            )
            flatCoeffs.append(contentsOf: [section.b0, section.b1, section.b2, section.a1, section.a2])
        }
        autoEqSetup = flatCoeffs.withUnsafeBufferPointer { ptr in
            guard let base = ptr.baseAddress else { return nil }
            return vDSP_biquad_CreateSetupD(base, vDSP_Length(Self.autoEqSectionCount))
        }
    }

    private func rebuildFilterSetupLocked() {
        var flatCoeffs = [Double]()
        flatCoeffs.reserveCapacity(5 * Self.sectionCount)

        let shelf = BiquadTransferMath.subBassShelfSection(
            bassBoostPercent: config.bassBoostPercent,
            sampleRate: sampleRate
        )
        flatCoeffs.append(contentsOf: [shelf.b0, shelf.b1, shelf.b2, shelf.a1, shelf.a2])

        for i in 0..<10 {
            let section: BiquadTransferMath.NormalizedSection
            if i < config.bands.count && config.bands[i].enabled {
                let b = config.bands[i]
                section = BiquadTransferMath.peakingSection(
                    centerHz: b.frequencyHz,
                    gainDb: b.gainDb,
                    qFactor: b.qFactor,
                    sampleRate: sampleRate
                )
            } else {
                section = .identity
            }
            flatCoeffs.append(contentsOf: [section.b0, section.b1, section.b2, section.a1, section.a2])
        }

        let oldSetup = biquadSetup
        biquadSetup = flatCoeffs.withUnsafeBufferPointer { ptr in
            guard let base = ptr.baseAddress else { return nil }
            return vDSP_biquad_CreateSetupD(base, vDSP_Length(Self.sectionCount))
        }
        if let old = oldSetup {
            vDSP_biquad_DestroySetupD(old)
        }
    }

    /// Processes planar Float32 stereo buffers in-place on CoreAudio's realtime thread.
    public func processStereoInPlace(
        left: UnsafeMutablePointer<Float>,
        right: UnsafeMutablePointer<Float>,
        frameCount: Int
    ) {
        guard frameCount > 0 else { return }
        lock.lock()
        defer { lock.unlock() }

        let count = min(frameCount, Self.maxFrames)
        let cfg = config

        // Capture raw PRE-EQ input samples first so Auto-Adaptive Mode never feeds back on its own EQ!
        let inputPeak = ingestPreEqSamplesLocked(left: left, right: right, count: count)

        // Fast digital-silence short-circuit: once biquad/lookahead tails settle (~170ms of silence),
        // skip vDSP_biquadD + dynamics completely for ~0.0% idle DSP CPU on Apple Silicon.
        if inputPeak < 0.00001 {
            consecutiveSilentFrames += count
            if consecutiveSilentFrames > 8192 {
                return
            }
        } else {
            consecutiveSilentFrames = 0
        }

        if !cfg.dspEnabled {
            ingestVisualizerSamplesLocked(left: left, right: right, count: count)
            return
        }

        // Convert Float32 -> Float64 via vDSP_vspdp
        vDSP_vspdp(left, 1, &leftDoubleIn, 1, vDSP_Length(count))
        vDSP_vspdp(right, 1, &rightDoubleIn, 1, vDSP_Length(count))

        // Apply headroom-safe Preamp via vDSP_vsmulD
        var gain = linearPreamp
        vDSP_vsmulD(leftDoubleIn, 1, &gain, &leftDoubleIn, 1, vDSP_Length(count))
        vDSP_vsmulD(rightDoubleIn, 1, &gain, &rightDoubleIn, 1, vDSP_Length(count))

        // Series AutoEQ Headphone Calibration BEFORE creative EQ
        if let autoSetup = autoEqSetup {
            vDSP_biquadD(autoSetup, &autoEqDelayLeft, leftDoubleIn, 1, &leftDoubleIn, 1, vDSP_Length(count))
            vDSP_biquadD(autoSetup, &autoEqDelayRight, rightDoubleIn, 1, &rightDoubleIn, 1, vDSP_Length(count))
        }

        // Execute 11-section 64-bit cascaded biquad EQ on Apple Silicon SIMD units
        if let setup = biquadSetup {
            vDSP_biquadD(setup, &delayLeft, leftDoubleIn, 1, &leftDoubleOut, 1, vDSP_Length(count))
            vDSP_biquadD(setup, &delayRight, rightDoubleIn, 1, &rightDoubleOut, 1, vDSP_Length(count))
        } else {
            for i in 0..<count {
                leftDoubleOut[i] = leftDoubleIn[i]
                rightDoubleOut[i] = rightDoubleIn[i]
            }
        }

        let useMbc = cfg.mbcEnabled
        let useNightMode = cfg.nightModeEnabled
        let useLimiter = cfg.limiterEnabled
        let width = stereoWidthFactor
        let useWidth = width > 1.005 || cfg.orbit3dEnabled || cfg.binaural3dEnabled
        let orbitEnabled = cfg.orbit3dEnabled
        let orbitStep = orbitEnabled ? (2.0 * Double.pi * min(max(cfg.orbit3dSpeedHz, 0.05), 0.50) / sampleRate) : 0.0
        let orbitDepth = min(max(cfg.orbit3dDepthPercent, 15.0), 100.0) / 100.0
        let staticBalance = min(max(cfg.stereoBalance, -100.0), 100.0) / 100.0
        let useSpatialPan = orbitEnabled || abs(staticBalance) > 0.01

        // Boom 3D Pro DSP parameters
        let binauralEnabled = cfg.binaural3dEnabled
        let surroundMix = min(max(cfg.binauralSurroundIntensityPercent, 0.0), 100.0) / 100.0
        let roomNorm = min(max(cfg.binauralRoomSizePercent, 0.0), 100.0) / 100.0
        let crossfeedTapSamples = max(8, Int(0.00028 * sampleRate)) // ~0.28 ms HRTF ITD
        let roomTapSamples = max(32, min(Self.binauralDelayCapacity - 2, Int((0.003 + roomNorm * 0.021) * sampleRate)))
        let subPunchMix = min(max(cfg.subBassPunchPercent, 0.0), 100.0) / 100.0 * 0.38
        let fidelityMix = min(max(cfg.fidelityEnhancerPercent, 0.0), 100.0) / 100.0 * 0.24
        let subLpAlpha = 1.0 - exp(-2.0 * Double.pi * 65.0 / sampleRate)
        let subHpAlpha = 0.990
        let fidelityHpAlpha = 0.62
        let crossfeedLpAlpha = 1.0 - exp(-2.0 * Double.pi * 950.0 / sampleRate)
        let outGain = outputGainMultiplier

        // -0.1 dBFS ceiling = 10^(-0.1 / 20) = 0.9885530946569389
        let ceiling = 0.9885530946569389
        let attackCoeff = cachedAttackCoeff
        let releaseCoeff = cachedReleaseCoeff
        let compAttack = cachedCompAttack
        let compRelease = cachedCompRelease
        let nightAttack = cachedNightAttack
        let nightRelease = cachedNightRelease

        for i in 0..<count {
            var l = leftDoubleOut[i]
            var r = rightDoubleOut[i]

            // 1. Psychoacoustic Sub-Bass Punch (2nd/3rd harmonics from <65 Hz)
            if subPunchMix > 0.001 {
                subLpL += subLpAlpha * (l - subLpL)
                subLpR += subLpAlpha * (r - subLpR)
                let drvL = subLpL * 2.4
                let drvR = subLpR * 2.4
                let harmL = drvL / (1.0 + abs(drvL)) + 0.25 * (drvL * drvL)
                let harmR = drvR / (1.0 + abs(drvR)) + 0.25 * (drvR * drvR)
                let hpL = subHpAlpha * (subHpPrevOutL + harmL - subHpPrevInL)
                let hpR = subHpAlpha * (subHpPrevOutR + harmR - subHpPrevInR)
                subHpPrevInL = harmL
                subHpPrevOutL = hpL
                subHpPrevInR = harmR
                subHpPrevOutR = hpR
                l += hpL * subPunchMix
                r += hpR * subPunchMix
            }

            // 2. Fidelity Enhancer (dynamic high-shelf harmonic exciter >4.2 kHz)
            if fidelityMix > 0.001 {
                let hiL = fidelityHpAlpha * (fidelityHpPrevOutL + l - fidelityHpPrevInL)
                let hiR = fidelityHpAlpha * (fidelityHpPrevOutR + r - fidelityHpPrevInR)
                fidelityHpPrevInL = l
                fidelityHpPrevOutL = hiL
                fidelityHpPrevInR = r
                fidelityHpPrevOutR = hiR
                let excL = hiL + 0.35 * hiL * abs(hiL)
                let excR = hiR + 0.35 * hiR * abs(hiR)
                l += excL * fidelityMix
                r += excR * fidelityMix
            }

            // 3. Gentle studio soft-knee dynamic glue
            if useMbc {
                let det = max(abs(l), abs(r))
                if det > compressorEnvelope {
                    compressorEnvelope = compAttack * compressorEnvelope + (1.0 - compAttack) * det
                } else {
                    compressorEnvelope = compRelease * compressorEnvelope + (1.0 - compRelease) * det
                }
                if compressorEnvelope > 0.22 {
                    let overRatio = compressorEnvelope / 0.22
                    let compGain = 1.04 / (1.0 + 0.24 * (overRatio - 1.0))
                    l *= compGain
                    r *= compGain
                }
            }

            // 4. Night Mode (Smart Dialogue & Dynamic Downward Compressor + Makeup Gain)
            if useNightMode {
                let det = max(abs(l), abs(r))
                if det > nightModeEnvelope {
                    nightModeEnvelope = nightAttack * nightModeEnvelope + (1.0 - nightAttack) * det
                } else {
                    nightModeEnvelope = nightRelease * nightModeEnvelope + (1.0 - nightRelease) * det
                }
                let threshold = 0.063 // ~ -24 dBFS
                var nightGain = 1.95 // +5.8 dB quiet-dialogue makeup gain
                if nightModeEnvelope > threshold {
                    let over = nightModeEnvelope / threshold
                    // 4:1 downward compression above -24 dBFS
                    let compressed = pow(over, -0.75)
                    nightGain *= compressed
                }
                l *= nightGain
                r *= nightGain
            }

            // 5. Phase-coherent Mid/Side stereo soundstage widener
            if useWidth {
                let binauralWidth = binauralEnabled ? (1.18 + surroundMix * 0.48) : 1.0
                let effectiveWidth = max(orbitEnabled ? max(width, 1.32) : width, binauralWidth)
                let mid = 0.5 * (l + r)
                let side = 0.5 * (l - r) * effectiveWidth
                l = mid + side
                r = mid - side
            }

            // 6. 3D Binaural Virtual Surround (HRTF crossfeed + early-reflection room virtualizer)
            if binauralEnabled && surroundMix > 0.001 {
                binauralDelayL[binauralWriteIdx] = l
                binauralDelayR[binauralWriteIdx] = r

                let crossIdx = (binauralWriteIdx - crossfeedTapSamples + Self.binauralDelayCapacity) & Self.binauralDelayMask
                let roomIdxL = (binauralWriteIdx - roomTapSamples + Self.binauralDelayCapacity) & Self.binauralDelayMask
                let roomIdxR = (binauralWriteIdx - ((roomTapSamples * 5) / 4) + Self.binauralDelayCapacity) & Self.binauralDelayMask

                crossfeedLpL += crossfeedLpAlpha * (binauralDelayR[crossIdx] - crossfeedLpL)
                crossfeedLpR += crossfeedLpAlpha * (binauralDelayL[crossIdx] - crossfeedLpR)

                let earlyL = binauralDelayR[roomIdxL] * 0.16 * (0.4 + 0.6 * roomNorm)
                let earlyR = binauralDelayL[roomIdxR] * 0.16 * (0.4 + 0.6 * roomNorm)

                l = l + (crossfeedLpL * 0.22 + earlyL) * surroundMix
                r = r + (crossfeedLpR * 0.22 + earlyR) * surroundMix

                binauralWriteIdx = (binauralWriteIdx + 1) & Self.binauralDelayMask
            }

            // 7. 8D / 3D Ear-to-Ear Orbit Panner + L/R Balance
            if useSpatialPan {
                if orbitEnabled {
                    orbitPhaseRad += orbitStep
                    if orbitPhaseRad >= 2.0 * Double.pi { orbitPhaseRad -= 2.0 * Double.pi }
                }
                let pan = min(max((orbitEnabled ? sin(orbitPhaseRad) * orbitDepth : 0.0) + staticBalance, -1.0), 1.0)
                let angle = (pan + 1.0) * (Double.pi * 0.25)
                let gL = cos(angle) * 1.18
                let gR = sin(angle) * 1.18
                l *= gL
                r *= gR
            }

            // Per-app / master output gain multiplier (0% - 200%)
            if abs(outGain - 1.0) > 0.0001 {
                l *= outGain
                r *= outGain
            }

            // 8. Transparent 64-sample (~1.3 ms) stereo-linked -0.1 dBFS lookahead brickwall limiter
            if useLimiter {
                let lookPeak = max(abs(l), abs(r))
                let targetGain = lookPeak > ceiling ? (ceiling / lookPeak) : 1.0
                if targetGain < limiterEnvelope {
                    limiterEnvelope = attackCoeff * limiterEnvelope + (1.0 - attackCoeff) * targetGain
                } else {
                    limiterEnvelope = releaseCoeff * limiterEnvelope + (1.0 - releaseCoeff) * targetGain
                }
                let delayedL = lookaheadLeft[lookaheadWriteIdx]
                let delayedR = lookaheadRight[lookaheadWriteIdx]
                lookaheadLeft[lookaheadWriteIdx] = l
                lookaheadRight[lookaheadWriteIdx] = r
                lookaheadWriteIdx = (lookaheadWriteIdx + 1) & Self.lookaheadMask

                let safetyPeak = max(abs(delayedL), abs(delayedR)) * limiterEnvelope
                let finalGain = safetyPeak > ceiling ? (limiterEnvelope * (ceiling / safetyPeak)) : limiterEnvelope
                l = delayedL * finalGain
                r = delayedR * finalGain
            }

            left[i] = Float(min(max(l, -0.999), 0.999))
            right[i] = Float(min(max(r, -0.999), 0.999))
        }

        ingestVisualizerSamplesLocked(left: left, right: right, count: count)
    }

    public func isAudioCurrentlyActive() -> Bool {
        lock.lock()
        let ts = lastActiveAudioTimestamp
        lock.unlock()
        return (ProcessInfo.processInfo.systemUptime - ts) < 0.45
    }

    @discardableResult
    private func ingestPreEqSamplesLocked(
        left: UnsafePointer<Float>,
        right: UnsafePointer<Float>,
        count: Int
    ) -> Float {
        var sumSq: Float = 0.0
        var peakSignal: Float = 0.0
        for i in 0..<count {
            let mono = 0.5 * (left[i] + right[i])
            preEqMonoRing[preEqWriteIndex] = mono
            preEqWriteIndex = (preEqWriteIndex + 1) & (Self.fftLength - 1)
            sumSq += mono * mono
            let a = abs(mono)
            if a > peakSignal { peakSignal = a }
        }
        let rms = sqrtf(sumSq / Float(max(1, count)))
        preEqRmsEma += 0.25 * (rms - preEqRmsEma)
        preEqPeakEma += (peakSignal > preEqPeakEma ? 0.50 : 0.14) * (peakSignal - preEqPeakEma)
        if peakSignal > 0.0020 {
            lastActiveAudioTimestamp = ProcessInfo.processInfo.systemUptime
        }
        return peakSignal
    }

    private func ingestVisualizerSamplesLocked(
        left: UnsafePointer<Float>,
        right: UnsafePointer<Float>,
        count: Int
    ) {
        var peakSignal: Float = 0.0
        for i in 0..<count {
            let mono = 0.5 * (left[i] + right[i])
            monoRing[ringWriteIndex] = mono
            ringWriteIndex = (ringWriteIndex + 1) & (Self.fftLength - 1)
            let a = abs(mono)
            if a > peakSignal { peakSignal = a }
        }
        if peakSignal > 0.0025 {
            lastActiveAudioTimestamp = ProcessInfo.processInfo.systemUptime
        }
    }

    /// Computes the latest 32-bin logarithmic FFT & 64-point waveform frame on demand for the UI.
    public func snapshotVisualizerFrame() -> VisualizerFrame {
        lock.lock()
        defer { lock.unlock() }

        let now = ProcessInfo.processInfo.systemUptime
        let active = (now - lastActiveAudioTimestamp) < 0.45
        let cfg = config
        let sens = Float(min(max(cfg.visualizerSensitivity, 0.4), 2.5))
        let smooth = Float(min(max(cfg.visualizerSmoothing, 0.15), 0.85))
        let attackAlpha = min(max(0.28 + smooth * 0.55, 0.20), 0.88)
        let releaseAlpha = min(max(0.08 + smooth * 0.28, 0.08), 0.42)

        var targetBins = [Float](repeating: 0.0, count: DspConstants.visualizerBinCount)
        var targetWave = [Float](repeating: 0.0, count: DspConstants.visualizerWavePoints)

        if active, let dft = dftRealSetup {
            // Unwrap ring buffer in chronological order and apply Hann window
            for i in 0..<Self.fftLength {
                let idx = (ringWriteIndex + i) & (Self.fftLength - 1)
                fftWindowed[i] = monoRing[idx] * hannWindow[i]
            }

            let step = Self.fftLength / DspConstants.visualizerWavePoints
            for w in 0..<DspConstants.visualizerWavePoints {
                let idx = (ringWriteIndex + w * step) & (Self.fftLength - 1)
                targetWave[w] = min(max(monoRing[idx] * sens * 1.4, -1.0), 1.0)
            }

            vDSP_DFT_Execute(dft, fftWindowed, fftImagZero, &fftOutReal, &fftOutImag)

            let half = Self.fftLength / 2
            let binHz = sampleRate / Double(Self.fftLength)
            for b in 0..<DspConstants.visualizerBinCount {
                let lowHz = logBinEdges[b]
                let highHz = logBinEdges[b + 1]
                let startK = max(1, Int(lowHz / binHz))
                let endK = max(startK, min(half - 1, Int(highHz / binHz)))
                var sumMag: Float = 0.0
                var countK: Int = 0
                if startK <= endK {
                    for k in startK...endK {
                        let mag = hypot(fftOutReal[k], fftOutImag[k]) / Float(Self.fftLength)
                        sumMag += mag
                        countK += 1
                    }
                }
                let avgMag = countK > 0 ? (sumMag / Float(countK)) : 0.0
                let pinkTilt = 1.0 + (Float(b) / Float(DspConstants.visualizerBinCount)) * 1.35
                let scaled = avgMag > 0.00015
                    ? min(max((20.0 * log10(avgMag * pinkTilt * 420.0 + 1.0)) / 34.0, 0.0), 1.0)
                    : 0.0
                targetBins[b] = min(max(scaled * sens, 0.0), 1.0)
            }
        }

        for i in 0..<DspConstants.visualizerBinCount {
            let cur = smoothBins[i]
            let tgt = targetBins[i]
            let alpha = tgt > cur ? attackAlpha : releaseAlpha
            let next = cur + (tgt - cur) * alpha
            smoothBins[i] = next < 0.004 ? 0.0 : min(max(next, 0.0), 1.0)
            if smoothBins[i] >= peakHoldBins[i] {
                peakHoldBins[i] = smoothBins[i]
            } else {
                peakHoldBins[i] = max(peakHoldBins[i] - 0.014, smoothBins[i])
            }
        }

        for i in 0..<DspConstants.visualizerWavePoints {
            smoothWave[i] += (targetWave[i] - smoothWave[i]) * 0.48
            if abs(smoothWave[i]) < 0.003 { smoothWave[i] = 0.0 }
        }

        let bassAvg = smoothBins[0..<8].reduce(0, +) / 8.0
        let vocalAvg = smoothBins[15..<24].reduce(0, +) / 9.0
        let highAvg = smoothBins[24..<31].reduce(0, +) / 7.0

        let tgtBass = min(max(bassAvg * 1.22, 0.0), 1.0)
        let tgtVocal = min(max(vocalAvg * 1.18, 0.0), 1.0)
        let tgtHigh = min(max(highAvg * 1.20, 0.0), 1.0)

        smoothBass += (tgtBass - smoothBass) * (tgtBass > smoothBass ? 0.55 : 0.20)
        smoothVocal += (tgtVocal - smoothVocal) * (tgtVocal > smoothVocal ? 0.50 : 0.22)
        smoothHigh += (tgtHigh - smoothHigh) * (tgtHigh > smoothHigh ? 0.50 : 0.24)

        let rms = sqrt(smoothBass * smoothBass * 0.45 + smoothVocal * smoothVocal * 0.35 + smoothHigh * smoothHigh * 0.20)

        if active {
            let speed = Float(min(max(cfg.edgeSpeed, 0.3), 2.5))
            phaseAccumulator = (phaseAccumulator + (0.065 + smoothBass * 0.095 + smoothVocal * 0.085) * speed)
                .truncatingRemainder(dividingBy: 2.0 * Float.pi)
        }

        return VisualizerFrame(
            spectrum: smoothBins,
            peakHold: peakHoldBins,
            waveform: smoothWave,
            subBassLevel: smoothBass < 0.005 ? 0.0 : smoothBass,
            vocalMidLevel: smoothVocal < 0.005 ? 0.0 : smoothVocal,
            highShimmerLevel: smoothHigh < 0.005 ? 0.0 : smoothHigh,
            overallRms: rms < 0.005 ? 0.0 : min(max(rms, 0.0), 1.0),
            isAudioActive: active,
            phaseRad: phaseAccumulator
        )
    }

    /// Computes pink-noise-compensated 5-band PRE-EQ perceptual audio features for Smart Auto Preset switching.
    public func snapshotPreEqFeatures() -> PreEqAudioFeatures {
        lock.lock()
        defer { lock.unlock() }

        let now = ProcessInfo.processInfo.systemUptime
        let active = (now - lastActiveAudioTimestamp) < 0.45
        guard active, let dft = dftRealSetup else {
            return PreEqAudioFeatures(
                sub: 0.2, midBass: 0.2, vocal: 0.2, presence: 0.2, air: 0.2,
                rms: 0.0, crest: 0.0, centroid: 0.4, isActive: false
            )
        }

        for i in 0..<Self.fftLength {
            let idx = (preEqWriteIndex + i) & (Self.fftLength - 1)
            fftWindowed[i] = preEqMonoRing[idx] * hannWindow[i]
        }
        vDSP_DFT_Execute(dft, fftWindowed, fftImagZero, &fftOutReal, &fftOutImag)

        let half = Self.fftLength / 2
        let binHz = Float(sampleRate / Double(Self.fftLength))

        var eSub: Float = 0, cSub: Float = 0
        var eMid: Float = 0, cMid: Float = 0
        var eVoc: Float = 0, cVoc: Float = 0
        var ePre: Float = 0, cPre: Float = 0
        var eAir: Float = 0, cAir: Float = 0
        var weightedFreqSum: Float = 0
        var totalWeight: Float = 0

        for k in 1..<half {
            let freq = Float(k) * binHz
            if freq < 28.0 || freq > 16000.0 { continue }
            let mag = hypot(fftOutReal[k], fftOutImag[k]) / Float(Self.fftLength)
            // Pink-noise perceptual compensation (+3 dB/octave = sqrt(f / 500)) so bass doesn't drown out vocals/highs
            let pinkComp = sqrtf(freq / 500.0)
            let pMag = mag * pinkComp

            weightedFreqSum += log2f(max(freq, 28.0) / 28.0) * pMag
            totalWeight += pMag

            if freq < 85.0 {
                eSub += pMag; cSub += 1
            } else if freq < 240.0 {
                eMid += pMag; cMid += 1
            } else if freq < 2400.0 {
                eVoc += pMag; cVoc += 1
            } else if freq < 6000.0 {
                ePre += pMag; cPre += 1
            } else {
                eAir += pMag; cAir += 1
            }
        }

        // Mean perceptual magnitude per band (normalized by band bin count so wide bands don't overpower narrow bands)
        let bSub = cSub > 0 ? (eSub / cSub) * 0.72 : 0.0
        let bMid = cMid > 0 ? (eMid / cMid) * 0.90 : 0.0
        let bVoc = cVoc > 0 ? (eVoc / cVoc) * 1.35 : 0.0
        let bPre = cPre > 0 ? (ePre / cPre) * 1.45 : 0.0
        let bAir = cAir > 0 ? (eAir / cAir) * 1.55 : 0.0
        let sumBands = bSub + bMid + bVoc + bPre + bAir

        guard sumBands > 0.00008 else {
            return PreEqAudioFeatures(
                sub: 0.2, midBass: 0.2, vocal: 0.2, presence: 0.2, air: 0.2,
                rms: 0.0, crest: 0.0, centroid: 0.4, isActive: false
            )
        }

        // Log-normalized spectral centroid in [0, 1] (log2(16000/28) ≈ 9.16 octaves)
        let normCentroid = totalWeight > 0 ? min(max((weightedFreqSum / totalWeight) / 9.16, 0.0), 1.0) : 0.45
        let normRms = min(max(preEqRmsEma * 3.8, 0.0), 1.0)
        let crestRaw = preEqRmsEma > 0.001 ? (preEqPeakEma / preEqRmsEma) : 1.0
        let normCrest = min(max((crestRaw - 1.4) / 4.2, 0.0), 1.0)

        return PreEqAudioFeatures(
            sub: bSub / sumBands,
            midBass: bMid / sumBands,
            vocal: bVoc / sumBands,
            presence: bPre / sumBands,
            air: bAir / sumBands,
            rms: normRms,
            crest: normCrest,
            centroid: normCentroid,
            isActive: true
        )
    }
}
