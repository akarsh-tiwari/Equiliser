import AppKit
import AVFoundation
import AudioToolbox
import CoreAudio
import Foundation
import os

/// Native macOS 14.2+ CoreAudio Process Tap bridge (`AudioHardwareCreateProcessTap`) paired with a
/// private Aggregate Device (`kAudioAggregateDeviceIsPrivateKey: true`) for global and per-app DSP.
@available(macOS 14.2, *)
private final class CoreAudioProcessTapBridge {
    private static let maxFrames = 4096

    let kernel: AccelerateDspKernel
    private var tapID: AudioObjectID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateDeviceID: AudioDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?

    private let scratchLeft: UnsafeMutablePointer<Float>
    private let scratchRight: UnsafeMutablePointer<Float>

    public private(set) var sampleRate: Double
    let outputDeviceId: AudioDeviceID
    let outputDeviceUID: String

    private(set) var ioCallbackCount: Int = 0
    private(set) var hasReceivedNonZeroSignal: Bool = false
    private var consecutiveSilentCycles: Int = 0

    init(
        outputDeviceId: AudioDeviceID,
        outputDeviceUID: String,
        excludeProcessObjectIds: [AudioObjectID],
        includeProcessObjectIds: [AudioObjectID]? = nil,
        sampleRate: Double,
        kernel: AccelerateDspKernel
    ) throws {
        self.kernel = kernel
        self.sampleRate = sampleRate
        self.outputDeviceId = outputDeviceId
        self.outputDeviceUID = outputDeviceUID

        self.scratchLeft = UnsafeMutablePointer<Float>.allocate(capacity: Self.maxFrames)
        self.scratchRight = UnsafeMutablePointer<Float>.allocate(capacity: Self.maxFrames)
        self.scratchLeft.initialize(repeating: 0.0, count: Self.maxFrames)
        self.scratchRight.initialize(repeating: 0.0, count: Self.maxFrames)

        do {
            try setupTapAndAggregate(
                outputDeviceUID: outputDeviceUID,
                excludeProcessObjectIds: excludeProcessObjectIds,
                includeProcessObjectIds: includeProcessObjectIds
            )
        } catch {
            stopAndDispose()
            throw error
        }
    }

    deinit {
        stopAndDispose()
        scratchLeft.deallocate()
        scratchRight.deallocate()
    }

    private func setupTapAndAggregate(
        outputDeviceUID: String,
        excludeProcessObjectIds: [AudioObjectID],
        includeProcessObjectIds: [AudioObjectID]?
    ) throws {
        let tapDesc: CATapDescription
        if let includeIds = includeProcessObjectIds, !includeIds.isEmpty {
            tapDesc = CATapDescription(stereoMixdownOfProcesses: includeIds)
            tapDesc.name = "Equiliser Per-App Audio Tap"
        } else {
            tapDesc = CATapDescription(stereoGlobalTapButExcludeProcesses: excludeProcessObjectIds)
            tapDesc.name = "Equiliser System Audio Tap"
        }
        tapDesc.isPrivate = true
        tapDesc.muteBehavior = .mutedWhenTapped

        var createdTapID = AudioObjectID(kAudioObjectUnknown)
        let tapStatus = AudioHardwareCreateProcessTap(tapDesc, &createdTapID)
        guard tapStatus == noErr, createdTapID != AudioObjectID(kAudioObjectUnknown) else {
            throw NSError(
                domain: "EquiliserCoreAudio",
                code: Int(tapStatus),
                userInfo: [NSLocalizedDescriptionKey: "CoreAudio Process Tap failed (OSStatus \(tapStatus))."]
            )
        }
        self.tapID = createdTapID

        let tapUID = tapDesc.uuid.uuidString
        let aggUID = "com.equiliser.dsp.mac.tap.\(UUID().uuidString)"
        let aggDesc: [String: Any] = [
            kAudioAggregateDeviceNameKey as String: "Equiliser DSP Tap",
            kAudioAggregateDeviceUIDKey as String: aggUID,
            kAudioAggregateDeviceIsPrivateKey as String: true,
            kAudioAggregateDeviceMainSubDeviceKey as String: outputDeviceUID,
            kAudioAggregateDeviceClockDeviceKey as String: outputDeviceUID,
            kAudioAggregateDeviceSubDeviceListKey as String: [
                [kAudioSubDeviceUIDKey as String: outputDeviceUID]
            ],
            kAudioAggregateDeviceTapListKey as String: [
                [
                    kAudioSubTapUIDKey as String: tapUID,
                    kAudioSubTapDriftCompensationKey as String: true
                ]
            ]
        ]

        var createdAggID = AudioDeviceID(kAudioObjectUnknown)
        let aggStatus = AudioHardwareCreateAggregateDevice(aggDesc as CFDictionary, &createdAggID)
        guard aggStatus == noErr, createdAggID != AudioObjectID(kAudioObjectUnknown) else {
            throw NSError(
                domain: "EquiliserCoreAudio",
                code: Int(aggStatus),
                userInfo: [NSLocalizedDescriptionKey: "Failed to create private Aggregate Device (OSStatus \(aggStatus))."]
            )
        }
        self.aggregateDeviceID = createdAggID

        // Match DSP kernel sample rate to the active aggregate clock rate
        var aggRate: Float64 = sampleRate
        var rateSize = UInt32(MemoryLayout<Float64>.size)
        var rateAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        if AudioObjectGetPropertyData(createdAggID, &rateAddr, 0, nil, &rateSize, &aggRate) == noErr, aggRate > 8000.0 {
            self.sampleRate = aggRate
        }

        var createdProcID: AudioDeviceIOProcID?
        let procStatus = AudioDeviceCreateIOProcIDWithBlock(&createdProcID, createdAggID, nil) { [weak self] _, inInputData, _, outOutputData, _ in
            guard let self = self else { return }
            self.processAudioCycle(inInputData: inInputData, outOutputData: outOutputData)
        }
        guard procStatus == noErr, let procID = createdProcID else {
            throw NSError(
                domain: "EquiliserCoreAudio",
                code: Int(procStatus),
                userInfo: [NSLocalizedDescriptionKey: "Failed to attach Aggregate Device IOProc (OSStatus \(procStatus))."]
            )
        }
        self.ioProcID = procID

        let startStatus = AudioDeviceStart(createdAggID, procID)
        guard startStatus == noErr else {
            throw NSError(
                domain: "EquiliserCoreAudio",
                code: Int(startStatus),
                userInfo: [NSLocalizedDescriptionKey: "Failed to start Process Tap Aggregate Device (OSStatus \(startStatus))."]
            )
        }
    }

    private func processAudioCycle(
        inInputData: UnsafePointer<AudioBufferList>,
        outOutputData: UnsafeMutablePointer<AudioBufferList>
    ) {
        ioCallbackCount &+= 1
        let inList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inInputData))
        let outList = UnsafeMutableAudioBufferListPointer(outOutputData)
        guard outList.count >= 1 else { return }

        guard inList.count >= 1 else {
            zeroOutputBuffers(outList)
            return
        }

        // Extract input frames (supports both planar stereo and interleaved multi-channel)
        let frames: Int
        var cyclePeak: Float = 0.0
        if inList.count >= 2,
           let lData = inList[0].mData?.assumingMemoryBound(to: Float.self),
           let rData = inList[1].mData?.assumingMemoryBound(to: Float.self) {
            let count = min(Int(inList[0].mDataByteSize) / MemoryLayout<Float>.size, Self.maxFrames)
            guard count > 0 else {
                zeroOutputBuffers(outList)
                return
            }
            frames = count
            for i in 0..<frames {
                let l = lData[i]
                let r = rData[i]
                scratchLeft[i] = l
                scratchRight[i] = r
                let mag = max(abs(l), abs(r))
                if mag > cyclePeak { cyclePeak = mag }
            }
        } else if let data = inList[0].mData?.assumingMemoryBound(to: Float.self) {
            let channels = max(1, Int(inList[0].mNumberChannels))
            let count = min(Int(inList[0].mDataByteSize) / (channels * MemoryLayout<Float>.size), Self.maxFrames)
            guard count > 0 else {
                zeroOutputBuffers(outList)
                return
            }
            frames = count
            if channels >= 2 {
                for i in 0..<frames {
                    let l = data[i * channels]
                    let r = data[i * channels + 1]
                    scratchLeft[i] = l
                    scratchRight[i] = r
                    let mag = max(abs(l), abs(r))
                    if mag > cyclePeak { cyclePeak = mag }
                }
            } else {
                for i in 0..<frames {
                    let s = data[i]
                    scratchLeft[i] = s
                    scratchRight[i] = s
                    let mag = abs(s)
                    if mag > cyclePeak { cyclePeak = mag }
                }
            }
        } else {
            zeroOutputBuffers(outList)
            return
        }

        if cyclePeak > 0.0002 {
            hasReceivedNonZeroSignal = true
        }
        if cyclePeak < 0.000001 {
            consecutiveSilentCycles &+= 1
            if consecutiveSilentCycles > 32 {
                zeroOutputBuffers(outList)
                return
            }
        } else {
            consecutiveSilentCycles = 0
        }

        kernel.processStereoInPlace(left: scratchLeft, right: scratchRight, frameCount: frames)

        // Write processed audio directly into the physical output device buffers
        if outList.count >= 2,
           let lOut = outList[0].mData?.assumingMemoryBound(to: Float.self),
           let rOut = outList[1].mData?.assumingMemoryBound(to: Float.self) {
            let outFrames = min(frames, Int(outList[0].mDataByteSize) / MemoryLayout<Float>.size)
            for i in 0..<outFrames {
                lOut[i] = scratchLeft[i]
                rOut[i] = scratchRight[i]
            }
        } else if let data = outList[0].mData?.assumingMemoryBound(to: Float.self) {
            let channels = max(1, Int(outList[0].mNumberChannels))
            let outFrames = min(frames, Int(outList[0].mDataByteSize) / (channels * MemoryLayout<Float>.size))
            if channels >= 2 {
                for i in 0..<outFrames {
                    data[i * channels] = scratchLeft[i]
                    data[i * channels + 1] = scratchRight[i]
                }
            } else {
                for i in 0..<outFrames {
                    data[i] = 0.5 * (scratchLeft[i] + scratchRight[i])
                }
            }
        }
    }

    private func zeroOutputBuffers(_ outList: UnsafeMutableAudioBufferListPointer) {
        for idx in 0..<outList.count {
            if let ptr = outList[idx].mData {
                memset(ptr, 0, Int(outList[idx].mDataByteSize))
            }
        }
    }

    func stopAndDispose() {
        if let procID = ioProcID, aggregateDeviceID != AudioObjectID(kAudioObjectUnknown) {
            AudioDeviceStop(aggregateDeviceID, procID)
            AudioDeviceDestroyIOProcID(aggregateDeviceID, procID)
            ioProcID = nil
        }
        if aggregateDeviceID != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyAggregateDevice(aggregateDeviceID)
            aggregateDeviceID = AudioObjectID(kAudioObjectUnknown)
        }
        if tapID != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyProcessTap(tapID)
            tapID = AudioObjectID(kAudioObjectUnknown)
        }
    }
}

public struct AudioDeviceDescriptor: Identifiable, Equatable {
    public let id: AudioDeviceID
    public let name: String
    public let isInput: Bool
    public let isVirtualLoopback: Bool
}

/// CoreAudio Process Tap and `AVAudioEngine` host for Apple Silicon.
public final class CoreAudioSystemEngine {

    private static let autoIdleSilenceThresholdSec: TimeInterval = 15.0

    public let kernel = AccelerateDspKernel(sampleRate: 48000.0)

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var dspUnitNode: AVAudioUnitEQ?
    private var currentAudioFile: AVAudioFile?
    private var activityToken: NSObjectProtocol?

    public private(set) var isPlayingFile: Bool = false
    public private(set) var isLoopbackRunning: Bool = false
    public private(set) var isUsingNativeProcessTap: Bool = false
    public private(set) var isAutoIdleSleeping: Bool = false
    public private(set) var loadedTrackName: String?

    public var onIdleSleepChanged: ((Bool) -> Void)?
    public var onAudioProcessesChanged: (() -> Void)?
    public var onTapHealthFailure: ((String) -> Void)?
    public var onAudioCapturePermissionRequired: (() -> Void)?
    public var onActiveAudioSignalConfirmed: (() -> Void)?

    private var onOutputChanged: ((ConnectedMacOutput) -> Void)?
    private var propertyListenerBlock: AudioObjectPropertyListenerBlock?
    private var sampleRateListenerBlock: AudioObjectPropertyListenerBlock?
    private var listenedSampleRateDeviceId: AudioDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var processListListenerBlock: AudioObjectPropertyListenerBlock?
    private var idleWakeDeviceListenerBlock: AudioObjectPropertyListenerBlock?
    private var idleWakeDeviceId: AudioDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var idleWakeProcessListeners: [AudioObjectID: AudioObjectPropertyListenerBlock] = [:]
    private var idleMonitorTimer: DispatchSourceTimer?
    private var tapActivationUptime: TimeInterval = 0.0
    private var zeroSignalWhilePlayingTicks: Int = 0
    private var processTapBridge: AnyObject?
    private var perAppTapBridges: [String: AnyObject] = [:]
    private var lastAppliedConfig: PersistedDspConfig = PersistedDspConfig()
    private var isMixerTapInstalled: Bool = false
    private var adaptiveOffsetsDb: [Double] = Array(repeating: 0.0, count: 10)

    public init(onOutputChanged: ((ConnectedMacOutput) -> Void)? = nil) {
        self.onOutputChanged = onOutputChanged
        setupAudioGraph()
        registerDefaultOutputDeviceListener()
        registerProcessListListener()
    }

    deinit {
        shutdownAll()
    }

    private func setupAudioGraph() {
        engine.attach(playerNode)
        let format = engine.mainMixerNode.outputFormat(forBus: 0)
        let sr = format.sampleRate > 0 ? format.sampleRate : 48000.0
        kernel.updateConfig(PersistedDspConfig(), sampleRate: sr)

        let eqNode = AVAudioUnitEQ(numberOfBands: 11)
        engine.attach(eqNode)
        self.dspUnitNode = eqNode

        engine.connect(playerNode, to: eqNode, format: nil)
        engine.connect(eqNode, to: engine.mainMixerNode, format: nil)
    }

    private func installMixerTapIfNeeded() {
        guard !isMixerTapInstalled else { return }
        engine.mainMixerNode.installTap(onBus: 0, bufferSize: 512, format: nil) { [weak self] buffer, _ in
            guard let self = self,
                  let chData = buffer.floatChannelData else { return }
            let frames = Int(buffer.frameLength)
            let left = chData[0]
            let right = buffer.format.channelCount > 1 ? chData[1] : chData[0]
            self.kernel.processStereoInPlace(left: left, right: right, frameCount: frames)
        }
        isMixerTapInstalled = true
    }

    private func removeMixerTapIfInstalled() {
        guard isMixerTapInstalled else { return }
        engine.mainMixerNode.removeTap(onBus: 0)
        isMixerTapInstalled = false
    }

    private func effectiveDspConfig(for raw: PersistedDspConfig) -> PersistedDspConfig {
        raw
    }

    public func applyAdaptiveBandOffsets(_ offsetsDb: [Double], baseConfig: PersistedDspConfig) {
        if offsetsDb.count >= 10 {
            adaptiveOffsetsDb = Array(offsetsDb.prefix(10))
        } else {
            adaptiveOffsetsDb = Array(repeating: 0.0, count: 10)
        }
        if baseConfig.autoGenrePresetMode {
            syncParameters(baseConfig)
        }
    }

    public func clearAdaptiveBandOffsets() {
        adaptiveOffsetsDb = Array(repeating: 0.0, count: 10)
    }

    public func syncParameters(_ rawConfig: PersistedDspConfig) {
        lastAppliedConfig = rawConfig
        let config = effectiveDspConfig(for: rawConfig)
        let sr: Double
        if #available(macOS 14.2, *), let tap = processTapBridge as? CoreAudioProcessTapBridge {
            sr = tap.sampleRate
        } else {
            let outFormat = engine.outputNode.outputFormat(forBus: 0)
            sr = outFormat.sampleRate > 0 ? outFormat.sampleRate : 48000.0
        }
        kernel.updateConfig(config, sampleRate: sr)
        if isLoopbackRunning && !isAutoIdleSleeping {
            syncPerAppTaps(config: rawConfig)
        }

        guard let eqNode = dspUnitNode else { return }
        eqNode.bypass = !config.dspEnabled

        let effPreamp = BiquadTransferMath.effectivePreampDb(
            manualPreampDb: config.preampDb,
            autoPreamp: config.autoPreamp,
            bands: config.bands,
            bassBoostPercent: config.bassBoostPercent,
            autoEqProfileId: config.autoEqProfileId
        )
        eqNode.globalGain = Float(effPreamp)

        // Band 0: <90 Hz Sub-Bass Low-Shelf
        if eqNode.bands.count >= 11 {
            let shelfBand = eqNode.bands[0]
            shelfBand.filterType = .lowShelf
            shelfBand.frequency = 85.0
            shelfBand.bandwidth = 1.0
            shelfBand.gain = Float((min(max(config.bassBoostPercent, 0.0), 100.0) / 100.0) * 7.5)
            shelfBand.bypass = config.bassBoostPercent < 0.5 || !config.dspEnabled

            for i in 0..<10 {
                let hwBand = eqNode.bands[i + 1]
                hwBand.filterType = .parametric
                if i < config.bands.count {
                    let b = config.bands[i]
                    hwBand.frequency = Float(b.frequencyHz)
                    // Convert Q-factor to octave bandwidth: BW = (2 / ln(2)) * asinh(1 / (2 * Q))
                    let q = max(b.qFactor, 0.5)
                    let bwOct = (2.0 / log(2.0)) * asinh(1.0 / (2.0 * q))
                    hwBand.bandwidth = Float(min(max(bwOct, 0.15), 3.0))
                    hwBand.gain = Float(b.gainDb)
                    hwBand.bypass = !b.enabled || !config.dspEnabled
                } else {
                    hwBand.bypass = true
                }
            }
        }
    }

    // MARK: - Built-in Hi-Res Audio File Auditioning

    public func loadAndPlayAudioFile(url: URL, config: PersistedDspConfig) throws {
        stopPlayback()
        let file = try AVAudioFile(forReading: url)
        currentAudioFile = file
        loadedTrackName = url.deletingPathExtension().lastPathComponent

        syncParameters(config)
        installMixerTapIfNeeded()
        if !engine.isRunning {
            try engine.start()
        }

        playerNode.scheduleFile(file, at: nil, completionHandler: nil)
        playerNode.play()
        isPlayingFile = true
    }

    public func togglePlayPause() {
        guard currentAudioFile != nil else { return }
        if playerNode.isPlaying {
            playerNode.pause()
            isPlayingFile = false
            removeMixerTapIfInstalled()
            endActivityIfIdle()
        } else {
            installMixerTapIfNeeded()
            if !engine.isRunning {
                try? engine.start()
            }
            playerNode.play()
            isPlayingFile = true
        }
    }

    public func stopPlayback() {
        playerNode.stop()
        isPlayingFile = false
        removeMixerTapIfInstalled()
        endActivityIfIdle()
    }

    // MARK: - CoreAudio Process Tap Routing & Smart Auto-Idle Sleep

    public func setSystemLoopbackEnabled(_ enabled: Bool, config: PersistedDspConfig) throws {
        if enabled == isLoopbackRunning { return }
        lastAppliedConfig = config

        if enabled {
            guard #available(macOS 14.2, *) else {
                throw NSError(
                    domain: "EquiliserCoreAudio",
                    code: 14,
                    userInfo: [NSLocalizedDescriptionKey: "Requires macOS 14.2 Sonoma or newer for driverless audio processing"]
                )
            }

            removeMixerTapIfInstalled()
            if engine.isRunning {
                playerNode.stop()
                isPlayingFile = false
                engine.stop()
            }

            try attachActiveProcessTapBridges(config: config)
            self.isUsingNativeProcessTap = true
            self.isLoopbackRunning = true
            if isAutoIdleSleeping {
                isAutoIdleSleeping = false
                onIdleSleepChanged?(false)
            }
            startIdleSilenceMonitor()
            beginLowLatencyActivityIfNeeded()
        } else {
            stopIdleSilenceMonitor()
            unregisterIdleWakeListeners()
            stopActiveLoopbackBridges()
            unregisterSampleRateListener()
            if isAutoIdleSleeping {
                isAutoIdleSleeping = false
                onIdleSleepChanged?(false)
            }
            isLoopbackRunning = false
            isUsingNativeProcessTap = false
            endActivityIfIdle()
        }
    }

    /// Registers Equiliser DSP with macOS TCC `AudioCapture` so the app immediately appears
    /// under System Settings > Privacy & Security > Screen & System Audio Recording > System Audio Recording Only.
    @available(macOS 14.2, *)
    public func probeSystemAudioCapturePermissionEntry() {
        if isLoopbackRunning { return }
        var excludeIds: [AudioObjectID] = []
        if let ownObj = translateOwnPidToProcessObject() {
            excludeIds.append(ownObj)
        }
        let tapDesc = CATapDescription(stereoGlobalTapButExcludeProcesses: excludeIds)
        tapDesc.name = "Equiliser System Audio Permission Probe"
        tapDesc.isPrivate = true
        tapDesc.muteBehavior = .unmuted

        var probeTapID = AudioObjectID(kAudioObjectUnknown)
        let status = AudioHardwareCreateProcessTap(tapDesc, &probeTapID)
        if status == noErr, probeTapID != AudioObjectID(kAudioObjectUnknown) {
            AudioHardwareDestroyProcessTap(probeTapID)
        }
    }

    @available(macOS 14.2, *)
    private func attachActiveProcessTapBridges(config: PersistedDspConfig) throws {
        guard let physicalOutputId = findPhysicalOutputDevice(),
              let outputUID = deviceUID(for: physicalOutputId) else {
            throw NSError(
                domain: "EquiliserCoreAudio",
                code: 13,
                userInfo: [NSLocalizedDescriptionKey: "No physical output device (Speakers / Headphones) found."]
            )
        }

        let targetRate = nominalSampleRate(for: physicalOutputId)
        kernel.updateConfig(effectiveDspConfig(for: config), sampleRate: targetRate)

        let myProcId = translateOwnPidToProcessObject() ?? {
            engine.prepare()
            return translateOwnPidToProcessObject()
        }()

        let overriddenProcIds = resolveOverriddenProcessObjectIds(config: config)
        let excludeIds = ((myProcId.map { [$0] } ?? []) + overriddenProcIds)
            .filter { $0 != AudioObjectID(kAudioObjectUnknown) }
        let tap = try CoreAudioProcessTapBridge(
            outputDeviceId: physicalOutputId,
            outputDeviceUID: outputUID,
            excludeProcessObjectIds: excludeIds,
            sampleRate: targetRate,
            kernel: kernel
        )
        self.processTapBridge = tap
        self.tapActivationUptime = ProcessInfo.processInfo.systemUptime
        self.zeroSignalWhilePlayingTicks = 0
        self.zeroSignalHintSentForCurrentTap = false
        kernel.updateConfig(effectiveDspConfig(for: config), sampleRate: tap.sampleRate)
        registerSampleRateListener(for: physicalOutputId)
        syncPerAppTaps(config: config)
        scheduleTapHealthCheck(for: tap)
    }

    @available(macOS 14.2, *)
    private func scheduleTapHealthCheck(for tap: CoreAudioProcessTapBridge) {
        // Allow up to 2.5s for Bluetooth A2DP headphones to spin up hardware IO callbacks.
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self, weak tap] in
            guard let self = self,
                  let tap = tap,
                  self.isLoopbackRunning,
                  !self.isAutoIdleSleeping,
                  (self.processTapBridge as? CoreAudioProcessTapBridge) === tap else { return }
            if tap.ioCallbackCount == 0 {
                try? self.setSystemLoopbackEnabled(false, config: self.lastAppliedConfig)
                self.onTapHealthFailure?("Audio stream callback did not start for this device. Stopped safely so system sound stays unmuted.")
            }
        }
    }

    private func latestTapActivityUptime() -> TimeInterval {
        var latest = max(tapActivationUptime, kernel.lastActiveUptime())
        if #available(macOS 14.2, *) {
            for (_, obj) in perAppTapBridges {
                if let bridge = obj as? CoreAudioProcessTapBridge {
                    latest = max(latest, bridge.kernel.lastActiveUptime())
                }
            }
        }
        return latest
    }

    private func hasAnyExternalProcessRunningOutput() -> Bool {
        guard #available(macOS 14.2, *) else { return false }
        return listActiveAudioProcesses().contains { $0.isRunningOutput }
    }

    private func startIdleSilenceMonitor() {
        stopIdleSilenceMonitor()
        guard isLoopbackRunning && !isAutoIdleSleeping else { return }
        let timer = DispatchSource.makeTimerSource(queue: .main)
        timer.schedule(deadline: .now() + 1.0, repeating: 1.0, leeway: .milliseconds(350))
        timer.setEventHandler { [weak self] in
            self?.evaluateAutoIdleSleepTick()
        }
        idleMonitorTimer = timer
        timer.resume()
    }

    private func stopIdleSilenceMonitor() {
        idleMonitorTimer?.cancel()
        idleMonitorTimer = nil
    }

    private var zeroSignalHintSentForCurrentTap: Bool = false

    private func evaluateAutoIdleSleepTick() {
        guard isLoopbackRunning, !isAutoIdleSleeping else { return }
        let externalPlaying = hasAnyExternalProcessRunningOutput()
        if #available(macOS 14.2, *),
           let bridge = processTapBridge as? CoreAudioProcessTapBridge {
            if bridge.hasReceivedNonZeroSignal {
                if zeroSignalWhilePlayingTicks > 0 || zeroSignalHintSentForCurrentTap {
                    zeroSignalWhilePlayingTicks = 0
                    zeroSignalHintSentForCurrentTap = false
                    onActiveAudioSignalConfirmed?()
                }
            } else if externalPlaying && bridge.ioCallbackCount > 40 {
                zeroSignalWhilePlayingTicks += 1
                if zeroSignalWhilePlayingTicks >= 8 && !zeroSignalHintSentForCurrentTap {
                    zeroSignalHintSentForCurrentTap = true
                    onAudioCapturePermissionRequired?()
                }
            } else {
                zeroSignalWhilePlayingTicks = 0
            }
        }
        let silentSec = ProcessInfo.processInfo.systemUptime - latestTapActivityUptime()
        guard silentSec >= Self.autoIdleSilenceThresholdSec else { return }
        guard !externalPlaying else { return }
        enterAutoIdleSleep()
    }

    private func enterAutoIdleSleep() {
        guard isLoopbackRunning, !isAutoIdleSleeping else { return }
        stopIdleSilenceMonitor()
        stopActiveLoopbackBridges()
        unregisterSampleRateListener()
        releaseActivityToken()
        isAutoIdleSleeping = true
        registerIdleWakeListeners()
        onIdleSleepChanged?(true)
    }

    private func wakeFromAutoIdleSleepIfNeeded() {
        guard isLoopbackRunning, isAutoIdleSleeping else { return }
        guard hasAnyExternalProcessRunningOutput() else { return }
        unregisterIdleWakeListeners()
        isAutoIdleSleeping = false
        if #available(macOS 14.2, *) {
            do {
                try attachActiveProcessTapBridges(config: lastAppliedConfig)
                startIdleSilenceMonitor()
                onIdleSleepChanged?(false)
            } catch {
                isAutoIdleSleeping = true
                registerIdleWakeListeners()
            }
        }
    }

    private func registerIdleWakeListeners() {
        unregisterIdleWakeListeners()
        if let outId = findPhysicalOutputDevice() {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                guard let self = self else { return }
                self.wakeFromAutoIdleSleepIfNeeded()
            }
            idleWakeDeviceListenerBlock = block
            idleWakeDeviceId = outId
            AudioObjectAddPropertyListenerBlock(outId, &addr, DispatchQueue.main, block)
        }
        refreshIdleProcessOutputListeners()
    }

    private func refreshIdleProcessOutputListeners() {
        guard isAutoIdleSleeping, #available(macOS 14.2, *) else { return }
        var listAddr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &listAddr,
            0,
            nil,
            &size
        ) == noErr, size > 0 else { return }

        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        var procIds = [AudioObjectID](repeating: AudioObjectID(kAudioObjectUnknown), count: count)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &listAddr,
            0,
            nil,
            &size,
            &procIds
        ) == noErr else { return }

        let ownPid = ProcessInfo.processInfo.processIdentifier
        var validIds = Set<AudioObjectID>()
        var runAddr = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyIsRunningOutput,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        for objId in procIds where objId != AudioObjectID(kAudioObjectUnknown) {
            guard let pid = processPID(for: objId), pid != ownPid else { continue }
            validIds.insert(objId)
            if idleWakeProcessListeners[objId] == nil {
                let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                    guard let self = self else { return }
                    self.wakeFromAutoIdleSleepIfNeeded()
                }
                if AudioObjectAddPropertyListenerBlock(objId, &runAddr, DispatchQueue.main, block) == noErr {
                    idleWakeProcessListeners[objId] = block
                }
            }
        }

        for (objId, block) in idleWakeProcessListeners where !validIds.contains(objId) {
            AudioObjectRemovePropertyListenerBlock(objId, &runAddr, DispatchQueue.main, block)
            idleWakeProcessListeners.removeValue(forKey: objId)
        }
    }

    private func unregisterIdleWakeListeners() {
        if let block = idleWakeDeviceListenerBlock,
           idleWakeDeviceId != AudioObjectID(kAudioObjectUnknown) {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            AudioObjectRemovePropertyListenerBlock(idleWakeDeviceId, &addr, DispatchQueue.main, block)
        }
        idleWakeDeviceListenerBlock = nil
        idleWakeDeviceId = AudioObjectID(kAudioObjectUnknown)

        if #available(macOS 14.2, *), !idleWakeProcessListeners.isEmpty {
            var runAddr = AudioObjectPropertyAddress(
                mSelector: kAudioProcessPropertyIsRunningOutput,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            for (objId, block) in idleWakeProcessListeners {
                AudioObjectRemovePropertyListenerBlock(objId, &runAddr, DispatchQueue.main, block)
            }
        }
        idleWakeProcessListeners.removeAll()
    }

    private func stopActiveLoopbackBridges() {
        if #available(macOS 14.2, *) {
            if let tap = processTapBridge as? CoreAudioProcessTapBridge {
                tap.stopAndDispose()
            }
            for (_, obj) in perAppTapBridges {
                (obj as? CoreAudioProcessTapBridge)?.stopAndDispose()
            }
        }
        processTapBridge = nil
        perAppTapBridges.removeAll()
    }

    public func shutdownAll() {
        playerNode.stop()
        isPlayingFile = false
        stopIdleSilenceMonitor()
        unregisterIdleWakeListeners()
        stopActiveLoopbackBridges()
        unregisterSampleRateListener()
        isAutoIdleSleeping = false
        isLoopbackRunning = false
        isUsingNativeProcessTap = false
        removeMixerTapIfInstalled()
        if engine.isRunning {
            engine.stop()
        }
        endActivityIfIdle()
        unregisterProcessListListener()
        unregisterDefaultOutputDeviceListener()
    }

    private func beginLowLatencyActivityIfNeeded() {}

    private func endActivityIfIdle() {
        if !isPlayingFile && !isLoopbackRunning {
            removeMixerTapIfInstalled()
            if engine.isRunning {
                engine.stop()
            }
            releaseActivityToken()
        }
    }

    public func releaseActivityToken() {
        if let token = activityToken {
            ProcessInfo.processInfo.endActivity(token)
            activityToken = nil
        }
    }

    public func enforceStrictAppNapWhenSilent(isAudioSignalActive: Bool) {
        if !isPlayingFile && !isLoopbackRunning {
            endActivityIfIdle()
        } else if isAudioSignalActive {
            beginLowLatencyActivityIfNeeded()
        } else {
            releaseActivityToken()
        }
    }

    // MARK: - CoreAudio Hardware Route Inspection

    public func inspectCurrentOutput() -> ConnectedMacOutput {
        var deviceId = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )

        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceId
        )
        guard status == noErr, deviceId != kAudioObjectUnknown else {
            return ConnectedMacOutput()
        }

        let name = deviceName(for: deviceId) ?? "MacBook Air Speakers"
        let transport = transportType(for: deviceId)
        let sampleRate = nominalSampleRate(for: deviceId)
        let lower = name.lowercased()
        let isVirtual = transport == kAudioDeviceTransportTypeVirtual ||
            lower.contains("blackhole") ||
            lower.contains("soundflower") ||
            lower.contains("loopback")

        let profile: MacOutputProfile
        if transport == kAudioDeviceTransportTypeBluetooth ||
            transport == kAudioDeviceTransportTypeBluetoothLE ||
            lower.contains("airpods") ||
            lower.contains("sony") ||
            lower.contains("beats") {
            profile = .BLUETOOTH
        } else if transport == kAudioDeviceTransportTypeUSB ||
                    transport == kAudioDeviceTransportTypeThunderbolt {
            profile = .USB_DAC
        } else if lower.contains("headphone") || lower.contains("external") {
            profile = .WIRED_HEADPHONES
        } else {
            profile = .SPEAKER
        }

        return ConnectedMacOutput(
            profile: profile,
            deviceName: name,
            sampleRateHz: sampleRate,
            isVirtualLoopback: isVirtual
        )
    }

    public func listAudioDevices() -> [AudioDeviceDescriptor] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize
        ) == noErr else { return [] }

        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var ids = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &dataSize,
            &ids
        ) == noErr else { return [] }

        return ids.compactMap { id in
            guard let name = deviceName(for: id) else { return nil }
            let hasInput = channelCount(for: id, scope: kAudioDevicePropertyScopeInput) > 0
            let transport = transportType(for: id)
            let uid = deviceUID(for: id) ?? ""
            let lower = name.lowercased()
            let isVirtual = transport == kAudioDeviceTransportTypeVirtual ||
                transport == kAudioDeviceTransportTypeAggregate ||
                uid.hasPrefix("com.equiliser.dsp.mac.tap.") ||
                lower.contains("equiliser dsp tap") ||
                lower.contains("blackhole") ||
                lower.contains("loopback")
            return AudioDeviceDescriptor(id: id, name: name, isInput: hasInput, isVirtualLoopback: isVirtual)
        }
    }

    private func defaultOutputDeviceId() -> AudioDeviceID? {
        var deviceId = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceId
        )
        return (status == noErr && deviceId != kAudioObjectUnknown) ? deviceId : nil
    }

    private func setDefaultOutputDevice(_ deviceId: AudioDeviceID) -> OSStatus {
        var id = deviceId
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        return AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            UInt32(MemoryLayout<AudioDeviceID>.size),
            &id
        )
    }

    public func listPhysicalOutputDevices() -> [(uid: String, name: String)] {
        listAudioDevices()
            .filter { !$0.isVirtualLoopback && channelCount(for: $0.id, scope: kAudioDevicePropertyScopeOutput) > 0 }
            .compactMap { dev in
                guard let uid = deviceUID(for: dev.id) else { return nil }
                return (uid: uid, name: dev.name)
            }
    }

    public func currentPhysicalOutputUID() -> String? {
        guard let id = findPhysicalOutputDevice() else { return nil }
        return deviceUID(for: id)
    }

    // MARK: - Per-App CoreAudio Process Enumeration & Tap Routing

    public func listActiveAudioProcesses() -> [AudioAppProcessInfo] {
        guard #available(macOS 14.2, *) else { return [] }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size
        ) == noErr, size > 0 else {
            return []
        }

        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        var procIds = [AudioObjectID](repeating: AudioObjectID(kAudioObjectUnknown), count: count)
        guard AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &procIds
        ) == noErr else {
            return []
        }

        let ownPid = ProcessInfo.processInfo.processIdentifier
        var results: [AudioAppProcessInfo] = []
        for objId in procIds where objId != AudioObjectID(kAudioObjectUnknown) {
            guard let pid = processPID(for: objId), pid != ownPid else { continue }
            let bundleId = processBundleID(for: objId) ?? ""
            let running = processIsRunningOutput(for: objId)
            let app = NSRunningApplication(processIdentifier: pid)
            let resolvedBundle = !bundleId.isEmpty ? bundleId : (app?.bundleIdentifier ?? "pid.\(pid)")
            let appName = app?.localizedName ?? resolvedBundle
            // Include actively playing apps or user-facing GUI apps with audio sessions
            if running || app != nil {
                results.append(AudioAppProcessInfo(
                    id: objId,
                    pid: pid,
                    bundleId: resolvedBundle,
                    name: appName,
                    isRunningOutput: running
                ))
            }
        }
        return results.sorted { lhs, rhs in
            if lhs.isRunningOutput != rhs.isRunningOutput { return lhs.isRunningOutput }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private func processPID(for processObjectId: AudioObjectID) -> pid_t? {
        var pid: pid_t = 0
        var size = UInt32(MemoryLayout<pid_t>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyPID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(processObjectId, &address, 0, nil, &size, &pid)
        return (status == noErr && pid > 0) ? pid : nil
    }

    private func processBundleID(for processObjectId: AudioObjectID) -> String? {
        var cfBundle: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<CFString?>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyBundleID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = withUnsafeMutablePointer(to: &cfBundle) { ptr in
            AudioObjectGetPropertyData(processObjectId, &address, 0, nil, &size, ptr)
        }
        guard status == noErr, let value = cfBundle?.takeRetainedValue() else { return nil }
        return value as String
    }

    private func processIsRunningOutput(for processObjectId: AudioObjectID) -> Bool {
        var isRunning: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioProcessPropertyIsRunningOutput,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(processObjectId, &address, 0, nil, &size, &isRunning)
        return status == noErr && isRunning != 0
    }

    private func effectiveValidOutputDeviceUID(_ rawUID: String?) -> String? {
        guard let uid = rawUID,
              !uid.isEmpty,
              !uid.hasPrefix("com.equiliser.dsp.mac.tap.") else { return nil }
        return findDeviceId(forUID: uid) != nil ? uid : nil
    }

    private func resolveOverriddenProcessObjectIds(config: PersistedDspConfig) -> [AudioObjectID] {
        guard #available(macOS 14.2, *) else { return [] }
        let active = listActiveAudioProcesses()
        var ids: [AudioObjectID] = []
        for proc in active {
            if let rule = config.perAppRules[proc.bundleId] {
                let validCustomOut = effectiveValidOutputDeviceUID(rule.outputDeviceUID) != nil
                if rule.isMuted || abs(rule.volumeMultiplier - 1.0) > 0.02 || validCustomOut || rule.eqPresetId != nil || rule.bypassEq {
                    ids.append(proc.id)
                }
            }
        }
        return ids
    }

    private func syncPerAppTaps(config: PersistedDspConfig) {
        guard #available(macOS 14.2, *), isLoopbackRunning, !isAutoIdleSleeping else { return }
        let activeProcesses = listActiveAudioProcesses()
        var activeOverriddenKeys = Set<String>()

        for proc in activeProcesses {
            guard let rule = config.perAppRules[proc.bundleId] else { continue }
            let validCustomOut = effectiveValidOutputDeviceUID(rule.outputDeviceUID)
            let needsDedicatedTap = rule.isMuted ||
                abs(rule.volumeMultiplier - 1.0) > 0.02 ||
                validCustomOut != nil ||
                rule.eqPresetId != nil ||
                rule.bypassEq
            guard needsDedicatedTap else { continue }

            activeOverriddenKeys.insert(proc.bundleId)
            let targetUID = validCustomOut ?? currentPhysicalOutputUID()
            guard let uid = targetUID,
                  let outDevId = findDeviceId(forUID: uid) ?? findPhysicalOutputDevice() else { continue }

            var appConfig = effectiveDspConfig(for: config)
            if rule.bypassEq {
                appConfig.dspEnabled = false
            } else if let overridePresetId = rule.eqPresetId,
                      let preset = MacBuiltInPresets.findById(overridePresetId) ?? config.customPresets.first(where: { $0.id == overridePresetId }) {
                appConfig.bands = preset.bands
                appConfig.bassBoostPercent = preset.bassBoostPercent
                appConfig.virtualizerPercent = preset.virtualizerPercent
                appConfig.preampDb = preset.preampDb
            }
            let gain = rule.isMuted ? 0.0 : rule.volumeMultiplier
            let rate = nominalSampleRate(for: outDevId)

            if let existing = perAppTapBridges[proc.bundleId] as? CoreAudioProcessTapBridge,
               existing.outputDeviceUID == uid,
               abs(existing.sampleRate - rate) < 1.0 {
                existing.kernel.updateConfig(appConfig, sampleRate: rate)
                existing.kernel.setOutputGainMultiplier(gain)
            } else {
                (perAppTapBridges[proc.bundleId] as? CoreAudioProcessTapBridge)?.stopAndDispose()
                let appKernel = AccelerateDspKernel(sampleRate: rate)
                appKernel.updateConfig(appConfig, sampleRate: rate)
                appKernel.setOutputGainMultiplier(gain)
                if let bridge = try? CoreAudioProcessTapBridge(
                    outputDeviceId: outDevId,
                    outputDeviceUID: uid,
                    excludeProcessObjectIds: [],
                    includeProcessObjectIds: [proc.id],
                    sampleRate: rate,
                    kernel: appKernel
                ) {
                    perAppTapBridges[proc.bundleId] = bridge
                }
            }
        }

        for (key, obj) in perAppTapBridges where !activeOverriddenKeys.contains(key) {
            (obj as? CoreAudioProcessTapBridge)?.stopAndDispose()
            perAppTapBridges.removeValue(forKey: key)
        }
    }

    private func findDeviceId(forUID uid: String) -> AudioDeviceID? {
        listAudioDevices().first(where: { deviceUID(for: $0.id) == uid })?.id
    }

    private func isVirtualDevice(_ id: AudioDeviceID) -> Bool {
        let name = (deviceName(for: id) ?? "").lowercased()
        let uid = deviceUID(for: id) ?? ""
        let transport = transportType(for: id)
        return transport == kAudioDeviceTransportTypeVirtual ||
            transport == kAudioDeviceTransportTypeAggregate ||
            uid.hasPrefix("com.equiliser.dsp.mac.tap.") ||
            name.contains("equiliser dsp tap") ||
            name.contains("blackhole") ||
            name.contains("loopback")
    }

    private func findPhysicalOutputDevice() -> AudioDeviceID? {
        if let current = defaultOutputDeviceId(),
           !isVirtualDevice(current),
           channelCount(for: current, scope: kAudioDevicePropertyScopeOutput) > 0 {
            return current
        }
        let physicalOutputs = listAudioDevices().filter {
            !$0.isVirtualLoopback && channelCount(for: $0.id, scope: kAudioDevicePropertyScopeOutput) > 0
        }
        // Prefer external/headphones/Bluetooth/USB over built-in speakers if available.
        return physicalOutputs.first(where: {
            let lower = $0.name.lowercased()
            return !lower.contains("macbook") && !lower.contains("built-in")
        })?.id ?? physicalOutputs.first?.id
    }

    private func deviceUID(for id: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceUID,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfUid: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<CFString?>.size)
        let err = withUnsafeMutablePointer(to: &cfUid) { ptr in
            AudioObjectGetPropertyData(id, &address, 0, nil, &size, ptr)
        }
        guard err == noErr, let value = cfUid?.takeRetainedValue() else { return nil }
        return value as String
    }

    private func translateOwnPidToProcessObject() -> AudioObjectID? {
        var pid = ProcessInfo.processInfo.processIdentifier
        var procObj = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyTranslatePIDToProcessObject,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            UInt32(MemoryLayout<pid_t>.size),
            &pid,
            &size,
            &procObj
        )
        return (status == noErr && procObj != AudioObjectID(kAudioObjectUnknown)) ? procObj : nil
    }

    private func deviceName(for id: AudioDeviceID) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioObjectPropertyName,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var cfName: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<CFString?>.size)
        let err = withUnsafeMutablePointer(to: &cfName) { ptr in
            AudioObjectGetPropertyData(id, &address, 0, nil, &size, ptr)
        }
        guard err == noErr, let value = cfName?.takeRetainedValue() else { return nil }
        return value as String
    }

    private func transportType(for id: AudioDeviceID) -> UInt32 {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyTransportType,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var transport: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        AudioObjectGetPropertyData(id, &address, 0, nil, &size, &transport)
        return transport
    }

    private func nominalSampleRate(for id: AudioDeviceID) -> Double {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var rate: Float64 = 48000.0
        var size = UInt32(MemoryLayout<Float64>.size)
        AudioObjectGetPropertyData(id, &address, 0, nil, &size, &rate)
        return rate > 0 ? rate : 48000.0
    }

    private func setNominalSampleRate(_ sampleRate: Double, for id: AudioDeviceID) {
        var rate = Float64(sampleRate)
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectSetPropertyData(
            id,
            &address,
            0,
            nil,
            UInt32(MemoryLayout<Float64>.size),
            &rate
        )
    }

    private func channelCount(for id: AudioDeviceID, scope: AudioObjectPropertyScope) -> Int {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else {
            return 0
        }
        let rawPtr = UnsafeMutableRawPointer.allocate(
            byteCount: Int(size),
            alignment: MemoryLayout<AudioBufferList>.alignment
        )
        defer { rawPtr.deallocate() }
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, rawPtr) == noErr else {
            return 0
        }
        let bufferList = UnsafeMutableAudioBufferListPointer(rawPtr.assumingMemoryBound(to: AudioBufferList.self))
        return bufferList.reduce(0) { $0 + Int($1.mNumberChannels) }
    }

    private func registerDefaultOutputDeviceListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self = self else { return }
            self.rebindProcessTapIfNeeded(force: false)
        }
        propertyListenerBlock = block
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            block
        )
    }

    private func registerSampleRateListener(for deviceId: AudioDeviceID) {
        unregisterSampleRateListener()
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self = self else { return }
            self.rebindProcessTapIfNeeded(force: true)
        }
        sampleRateListenerBlock = block
        listenedSampleRateDeviceId = deviceId
        AudioObjectAddPropertyListenerBlock(
            deviceId,
            &address,
            DispatchQueue.main,
            block
        )
    }

    private func unregisterSampleRateListener() {
        guard let block = sampleRateListenerBlock,
              listenedSampleRateDeviceId != AudioObjectID(kAudioObjectUnknown) else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyNominalSampleRate,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectRemovePropertyListenerBlock(
            listenedSampleRateDeviceId,
            &address,
            DispatchQueue.main,
            block
        )
        sampleRateListenerBlock = nil
        listenedSampleRateDeviceId = AudioObjectID(kAudioObjectUnknown)
    }

    private var processListDebounceWork: DispatchWorkItem?

    private func registerProcessListListener() {
        guard #available(macOS 14.2, *) else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            guard let self = self else { return }
            if self.isAutoIdleSleeping {
                self.refreshIdleProcessOutputListeners()
                self.wakeFromAutoIdleSleepIfNeeded()
            }
            self.processListDebounceWork?.cancel()
            let work = DispatchWorkItem { [weak self] in
                guard let self = self else { return }
                if self.isLoopbackRunning && !self.isAutoIdleSleeping {
                    self.syncPerAppTaps(config: self.lastAppliedConfig)
                }
                self.onAudioProcessesChanged?()
            }
            self.processListDebounceWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35, execute: work)
        }
        processListListenerBlock = block
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            block
        )
    }

    private func unregisterProcessListListener() {
        guard #available(macOS 14.2, *), let block = processListListenerBlock else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyProcessObjectList,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectRemovePropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            block
        )
        processListListenerBlock = nil
    }

    private func rebindProcessTapIfNeeded(force: Bool) {
        let output = inspectCurrentOutput()
        if isLoopbackRunning && isAutoIdleSleeping {
            if hasAnyExternalProcessRunningOutput() {
                wakeFromAutoIdleSleepIfNeeded()
            } else {
                registerIdleWakeListeners()
            }
            DispatchQueue.main.async {
                self.onOutputChanged?(output)
            }
            return
        }
        if #available(macOS 14.2, *),
           isLoopbackRunning,
           isUsingNativeProcessTap,
           !output.isVirtualLoopback,
           let newOutId = findPhysicalOutputDevice() ?? defaultOutputDeviceId(),
           let currentTap = processTapBridge as? CoreAudioProcessTapBridge,
           let newUID = deviceUID(for: newOutId) {
            let newRate = nominalSampleRate(for: newOutId)
            let deviceChanged = currentTap.outputDeviceId != newOutId
            let rateChanged = abs(currentTap.sampleRate - newRate) > 1.0
            if force || deviceChanged || rateChanged {
                currentTap.stopAndDispose()
                processTapBridge = nil
                kernel.updateConfig(effectiveDspConfig(for: lastAppliedConfig), sampleRate: newRate)
                let myProcId = translateOwnPidToProcessObject()
                let overridden = resolveOverriddenProcessObjectIds(config: lastAppliedConfig)
                let excludeIds = ((myProcId.map { [$0] } ?? []) + overridden)
                    .filter { $0 != AudioObjectID(kAudioObjectUnknown) }
                if let rebound = try? CoreAudioProcessTapBridge(
                    outputDeviceId: newOutId,
                    outputDeviceUID: newUID,
                    excludeProcessObjectIds: excludeIds,
                    sampleRate: newRate,
                    kernel: kernel
                ) {
                    processTapBridge = rebound
                    tapActivationUptime = ProcessInfo.processInfo.systemUptime
                    zeroSignalWhilePlayingTicks = 0
                    kernel.updateConfig(effectiveDspConfig(for: lastAppliedConfig), sampleRate: rebound.sampleRate)
                    registerSampleRateListener(for: newOutId)
                    syncPerAppTaps(config: lastAppliedConfig)
                    scheduleTapHealthCheck(for: rebound)
                }
            }
        }
        DispatchQueue.main.async {
            self.onOutputChanged?(output)
        }
    }

    private func unregisterDefaultOutputDeviceListener() {
        guard let block = propertyListenerBlock else { return }
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        AudioObjectRemovePropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            block
        )
        propertyListenerBlock = nil
    }
}
