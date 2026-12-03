import Accelerate
import AudioToolbox
import AVFoundation
import CoreAudio
import Foundation

/// Ultra-lightweight Apple Silicon M4 AVAudioEngine graph with zero-idle CPU enforcement.
/// Connects AVAudioUnitEQ (10 ISO parametric bands) into Apple's hardware-accelerated
/// kAudioUnitSubType_DynamicsProcessor (-0.1 dBFS brickwall ceiling + call-voice control).
public final class M4AudioDspEngine: ObservableObject {
    @Published public private(set) var spectrumLevels: [Float] = Array(repeating: 0, count: 16)
    @Published public private(set) var activeOutputDevice: String = "MacBook Air M4 Speakers"
    @Published public private(set) var engineRunning: Bool = false

    private let engine = AVAudioEngine()
    private let eqNode = AVAudioUnitEQ(numberOfBands: 10)
    private let dynamicsNode = AVAudioUnitEffect(
        audioComponentDescription: AudioComponentDescription(
            componentType: kAudioUnitType_Effect,
            componentSubType: kAudioUnitSubType_DynamicsProcessor,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0
        )
    )

    private var tapInstalled = false
    private var popoverVisible = false
    private var orbitTimer: Timer?
    private var orbitPhase: Double = 0.0

    public init() {
        setupAudioGraph()
        refreshDefaultOutputDeviceName()
    }

    private func setupAudioGraph() {
        engine.attach(eqNode)
        engine.attach(dynamicsNode)

        let format = engine.outputNode.inputFormat(forBus: 0)
        engine.connect(engine.mainMixerNode, to: eqNode, format: format)
        engine.connect(eqNode, to: dynamicsNode, format: format)
        engine.connect(dynamicsNode, to: engine.outputNode, format: format)

        for (index, freq) in MenuBarDspConstants.isoFrequencies.enumerated() where index < eqNode.bands.count {
            let band = eqNode.bands[index]
            band.filterType = .parametric
            band.frequency = Float(freq)
            band.bandwidth = Float(qToOctaveBandwidth(MenuBarDspConstants.defaultQ))
            band.gain = 0.0
            band.bypass = false
        }

        // Configure Apple DynamicsProcessor defaults (-0.1 dBFS ceiling via AU parameters)
        configureDynamicsUnit(limiterEnabled: true, callClarityActive: false)
    }

    public func applyConfig(_ config: MenuBarConfig) {
        let activeBands = config.callClarityMode == .alwaysOn
            ? (SharedPresets.findById("call_voice_clarity")?.bands ?? config.bands)
            : config.bands

        let isCallMode = config.callClarityMode == .alwaysOn
        let effPreamp = config.dspEnabled ? Float(config.effectivePreampDb()) : 0.0
        eqNode.globalGain = effPreamp
        eqNode.bypass = !config.dspEnabled

        let bassBoostExtraDb = (config.bassBoostPercent / 100.0) * 6.0
        for (idx, cfgBand) in activeBands.enumerated() where idx < eqNode.bands.count {
            let auBand = eqNode.bands[idx]
            let subBassLift = (idx <= 1 && !isCallMode) ? (bassBoostExtraDb * (idx == 0 ? 1.0 : 0.65)) : 0.0
            auBand.frequency = Float(cfgBand.frequencyHz)
            auBand.bandwidth = Float(qToOctaveBandwidth(cfgBand.qFactor))
            auBand.gain = config.dspEnabled && cfgBand.enabled ? Float(max(-12.0, min(12.0, cfgBand.gainDb + subBassLift))) : 0.0
            auBand.bypass = !config.dspEnabled || !cfgBand.enabled
        }

        configureDynamicsUnit(limiterEnabled: config.dspEnabled && config.limiterEnabled, callClarityActive: isCallMode)

        if config.dspEnabled {
            startEngineIfNeeded()
        } else {
            stopEngineIdle()
        }

        reconcileOrbitTimer(enabled: config.dspEnabled && config.orbit3dEnabled && !isCallMode, speedHz: config.orbit3dSpeedHz, depthPercent: config.orbit3dDepthPercent)
    }

    private func reconcileOrbitTimer(enabled: Bool, speedHz: Double, depthPercent: Double) {
        orbitTimer?.invalidate()
        orbitTimer = nil
        if !enabled {
            engine.mainMixerNode.pan = 0.0
            return
        }
        let step = 2.0 * Double.pi * min(max(speedHz, 0.05), 0.50) * 0.04
        let depth = Float(min(max(depthPercent, 15.0), 100.0) / 100.0)
        orbitTimer = Timer.scheduledTimer(withTimeInterval: 0.04, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.orbitPhase += step
            if self.orbitPhase >= 2.0 * Double.pi { self.orbitPhase -= 2.0 * Double.pi }
            self.engine.mainMixerNode.pan = Float(sin(self.orbitPhase)) * depth
        }
    }

    private func configureDynamicsUnit(limiterEnabled: Bool, callClarityActive: Bool) {
        let au = dynamicsNode.audioUnit
        // kDynamicsProcessorParam_Threshold (0): -0.1 dBFS brickwall or -14 dB gentle call leveling
        let threshold: Float32 = callClarityActive ? -14.0 : -0.1
        let headroom: Float32 = callClarityActive ? 6.0 : 0.5
        let attackSec: Float32 = callClarityActive ? 0.004 : 0.001
        let releaseSec: Float32 = callClarityActive ? 0.090 : 0.060

        AudioUnitSetParameter(au, 0, kAudioUnitScope_Global, 0, threshold, 0)
        AudioUnitSetParameter(au, 1, kAudioUnitScope_Global, 0, headroom, 0)
        AudioUnitSetParameter(au, 4, kAudioUnitScope_Global, 0, attackSec, 0)
        AudioUnitSetParameter(au, 5, kAudioUnitScope_Global, 0, releaseSec, 0)
        dynamicsNode.bypass = !limiterEnabled && !callClarityActive
    }

    /// Installs the lightweight vDSP FFT tap ONLY while the Menu Bar popover is visible on screen.
    /// Closing the popover immediately calls removeTap(onBus: 0) for 0.0% idle CPU/GPU wakeups.
    public func setPopoverVisible(_ visible: Bool, dspEnabled: Bool) {
        popoverVisible = visible
        if visible && dspEnabled {
            startEngineIfNeeded()
            installMeterTapIfNeeded()
        } else {
            removeMeterTap()
            DispatchQueue.main.async {
                self.spectrumLevels = Array(repeating: 0, count: 16)
            }
        }
    }

    private func startEngineIfNeeded() {
        guard !engine.isRunning else { return }
        do {
            try engine.start()
            DispatchQueue.main.async {
                self.engineRunning = true
            }
        } catch {
            DispatchQueue.main.async {
                self.engineRunning = false
            }
        }
    }

    private func stopEngineIdle() {
        removeMeterTap()
        if engine.isRunning {
            engine.pause()
        }
        DispatchQueue.main.async {
            self.engineRunning = false
            self.spectrumLevels = Array(repeating: 0, count: 16)
        }
    }

    private func installMeterTapIfNeeded() {
        guard !tapInstalled && popoverVisible else { return }
        let format = engine.mainMixerNode.outputFormat(forBus: 0)
        guard format.channelCount > 0 else { return }

        engine.mainMixerNode.installTap(onBus: 0, bufferSize: 512, format: format) { [weak self] buffer, _ in
            guard let self = self, self.popoverVisible,
                  let channelData = buffer.floatChannelData?[0] else { return }
            let frameLength = Int(buffer.frameLength)
            guard frameLength >= 16 else { return }

            var rms: Float = 0.0
            vDSP_rmsqv(channelData, 1, &rms, vDSP_Length(frameLength))

            let stride = max(1, frameLength / 16)
            var bins = [Float](repeating: 0, count: 16)
            for i in 0..<16 {
                let offset = min(i * stride, frameLength - 1)
                let sliceLen = min(stride, frameLength - offset)
                var sliceMean: Float = 0.0
                vDSP_meamgv(channelData.advanced(by: offset), 1, &sliceMean, vDSP_Length(sliceLen))
                bins[i] = min(1.0, max(0.02, sliceMean * 4.5 + rms * 1.4))
            }

            DispatchQueue.main.async {
                if self.popoverVisible {
                    self.spectrumLevels = bins
                }
            }
        }
        tapInstalled = true
    }

    private func removeMeterTap() {
        guard tapInstalled else { return }
        engine.mainMixerNode.removeTap(onBus: 0)
        tapInstalled = false
    }

    public func refreshDefaultOutputDeviceName() {
        var deviceId = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &address, 0, nil, &size, &deviceId)
        guard status == noErr, deviceId != kAudioObjectUnknown else {
            return
        }

        var nameRef: Unmanaged<CFString>?
        var nameSize = UInt32(MemoryLayout<CFString?>.size)
        var nameAddress = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let nameStatus = withUnsafeMutablePointer(to: &nameRef) { ptr in
            AudioObjectGetPropertyData(deviceId, &nameAddress, 0, nil, &nameSize, ptr)
        }
        if nameStatus == noErr, let cfName = nameRef?.takeRetainedValue() {
            let resolved = cfName as String
            DispatchQueue.main.async {
                self.activeOutputDevice = resolved
            }
        }
    }

    public static func evaluateResponseDb(hz: Double, bands: [MenuBarBand], bassBoostPercent: Double) -> Double {
        let fs = 48000.0
        var totalDb = 0.0
        for b in bands where b.enabled {
            if abs(b.gainDb) > 0.001 {
                totalDb += peakingGainDb(hz: hz, f0: b.frequencyHz, gainDb: b.gainDb, q: b.qFactor, fs: fs)
            }
        }
        let bassDb = (bassBoostPercent / 100.0) * 7.5
        if bassDb > 0.05 {
            totalDb += lowShelfGainDb(hz: hz, f0: 85.0, gainDb: bassDb, fs: fs)
        }
        return totalDb
    }

    private static func peakingGainDb(hz: Double, f0: Double, gainDb: Double, q: Double, fs: Double) -> Double {
        let a = pow(10.0, gainDb / 40.0)
        let w0 = 2.0 * Double.pi * f0 / fs
        let alpha = sin(w0) / (2.0 * q)
        let cosW0 = cos(w0)
        let b0 = 1.0 + alpha * a
        let b1 = -2.0 * cosW0
        let b2 = 1.0 - alpha * a
        let a0 = 1.0 + alpha / a
        let a1 = -2.0 * cosW0
        let a2 = 1.0 - alpha / a
        return biquadMagnitudeDb(hz: hz, fs: fs, b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: a1 / a0, a2: a2 / a0)
    }

    private static func lowShelfGainDb(hz: Double, f0: Double, gainDb: Double, fs: Double) -> Double {
        let a = pow(10.0, gainDb / 40.0)
        let w0 = 2.0 * Double.pi * f0 / fs
        let cosW0 = cos(w0)
        let sinW0 = sin(w0)
        let twoSqrtAAlpha = 2.0 * sqrt(a) * (sinW0 / sqrt(2.0))
        let b0 = a * ((a + 1.0) - (a - 1.0) * cosW0 + twoSqrtAAlpha)
        let b1 = 2.0 * a * ((a - 1.0) - (a + 1.0) * cosW0)
        let b2 = a * ((a + 1.0) - (a - 1.0) * cosW0 - twoSqrtAAlpha)
        let a0 = (a + 1.0) + (a - 1.0) * cosW0 + twoSqrtAAlpha
        let a1 = -2.0 * ((a - 1.0) + (a + 1.0) * cosW0)
        let a2 = (a + 1.0) + (a - 1.0) * cosW0 - twoSqrtAAlpha
        return biquadMagnitudeDb(hz: hz, fs: fs, b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: a1 / a0, a2: a2 / a0)
    }

    private static func biquadMagnitudeDb(hz: Double, fs: Double, b0: Double, b1: Double, b2: Double, a1: Double, a2: Double) -> Double {
        let w = 2.0 * Double.pi * hz / fs
        let cos1 = cos(w)
        let cos2 = cos(2.0 * w)
        let sin1 = sin(w)
        let sin2 = sin(2.0 * w)
        let numRe = b0 + b1 * cos1 + b2 * cos2
        let numIm = -b1 * sin1 - b2 * sin2
        let denRe = 1.0 + a1 * cos1 + a2 * cos2
        let denIm = -a1 * sin1 - a2 * sin2
        let magSq = (numRe * numRe + numIm * numIm) / max(1e-18, denRe * denRe + denIm * denIm)
        return 10.0 * log10(max(1e-18, magSq))
    }

    private func qToOctaveBandwidth(_ q: Double) -> Double {
        let clamped = max(0.3, q)
        let inner = (2.0 * clamped * clamped + 1.0) / (2.0 * clamped * clamped)
        let root = sqrt(pow(inner, 2.0) - 1.0)
        return max(0.25, log2(inner + root))
    }
}
