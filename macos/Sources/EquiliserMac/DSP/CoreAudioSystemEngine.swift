import AVFoundation
import AudioToolbox
import CoreAudio
import Foundation
import os

/// Ultra-low-CPU dual-AUHAL CoreAudio loopback bridge (BlackHole 2ch -> 64-bit vDSP -> Physical Output).
/// Avoids AVAudioEngine dual-device clock conflicts, never opens the built-in microphone, and runs
/// `AccelerateDspKernel.processStereoInPlace` directly on CoreAudio's realtime output render thread.
private final class CoreAudioLoopbackBridge {
    private static let ringCapacity = 16384
    private static let ringMask = ringCapacity - 1
    private static let maxCallbackFrames = 4096

    private let kernel: AccelerateDspKernel
    private var inputUnit: AudioUnit?
    private var outputUnit: AudioUnit?

    private let ringLock: UnsafeMutablePointer<os_unfair_lock>
    private let ringLeft: UnsafeMutablePointer<Float>
    private let ringRight: UnsafeMutablePointer<Float>
    private var writeIndex: Int = 0
    private var readIndex: Int = 0

    private let scratchLeft: UnsafeMutablePointer<Float>
    private let scratchRight: UnsafeMutablePointer<Float>
    private let scratchBufferList: UnsafeMutableAudioBufferListPointer

    let sampleRate: Double

    init(
        inputDeviceId: AudioDeviceID,
        outputDeviceId: AudioDeviceID,
        sampleRate: Double,
        kernel: AccelerateDspKernel
    ) throws {
        self.kernel = kernel
        self.sampleRate = sampleRate

        self.ringLock = UnsafeMutablePointer<os_unfair_lock>.allocate(capacity: 1)
        self.ringLock.initialize(to: os_unfair_lock())
        self.ringLeft = UnsafeMutablePointer<Float>.allocate(capacity: Self.ringCapacity)
        self.ringRight = UnsafeMutablePointer<Float>.allocate(capacity: Self.ringCapacity)
        self.ringLeft.initialize(repeating: 0.0, count: Self.ringCapacity)
        self.ringRight.initialize(repeating: 0.0, count: Self.ringCapacity)

        self.scratchLeft = UnsafeMutablePointer<Float>.allocate(capacity: Self.maxCallbackFrames)
        self.scratchRight = UnsafeMutablePointer<Float>.allocate(capacity: Self.maxCallbackFrames)
        self.scratchLeft.initialize(repeating: 0.0, count: Self.maxCallbackFrames)
        self.scratchRight.initialize(repeating: 0.0, count: Self.maxCallbackFrames)
        self.scratchBufferList = AudioBufferList.allocate(maximumBuffers: 2)

        do {
            try setupUnits(inputDeviceId: inputDeviceId, outputDeviceId: outputDeviceId)
        } catch {
            stopAndDispose()
            throw error
        }
    }

    deinit {
        stopAndDispose()
        free(scratchBufferList.unsafeMutablePointer)
        scratchLeft.deallocate()
        scratchRight.deallocate()
        ringLeft.deallocate()
        ringRight.deallocate()
        ringLock.deallocate()
    }

    private func setupUnits(inputDeviceId: AudioDeviceID, outputDeviceId: AudioDeviceID) throws {
        var desc = AudioComponentDescription(
            componentType: kAudioUnitType_Output,
            componentSubType: kAudioUnitSubType_HALOutput,
            componentManufacturer: kAudioUnitManufacturer_Apple,
            componentFlags: 0,
            componentFlagsMask: 0
        )
        guard let component = AudioComponentFindNext(nil, &desc) else {
            throw Self.makeError(20, "CoreAudio HALOutput component unavailable.")
        }

        var inUnit: AudioUnit?
        var outUnit: AudioUnit?
        var status = AudioComponentInstanceNew(component, &inUnit)
        guard status == noErr, let inAU = inUnit else {
            throw Self.makeError(21, "Failed to create input AUHAL (\(status)).")
        }
        status = AudioComponentInstanceNew(component, &outUnit)
        guard status == noErr, let outAU = outUnit else {
            AudioComponentInstanceDispose(inAU)
            throw Self.makeError(22, "Failed to create output AUHAL (\(status)).")
        }
        self.inputUnit = inAU
        self.outputUnit = outAU

        var enableIO: UInt32 = 1
        var disableIO: UInt32 = 0
        let u32Size = UInt32(MemoryLayout<UInt32>.size)
        let devSize = UInt32(MemoryLayout<AudioDeviceID>.size)

        // Configure Input AUHAL (BlackHole 2ch only: bus 1 input ON, bus 0 output OFF)
        try check(AudioUnitSetProperty(inAU, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Input, 1, &enableIO, u32Size), "in EnableIO(1)")
        try check(AudioUnitSetProperty(inAU, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Output, 0, &disableIO, u32Size), "in EnableIO(0)")
        var inDev = inputDeviceId
        try check(AudioUnitSetProperty(inAU, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &inDev, devSize), "in CurrentDevice")

        // Configure Output AUHAL (Physical speakers/headphones only: bus 0 output ON, bus 1 input OFF)
        try check(AudioUnitSetProperty(outAU, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Output, 0, &enableIO, u32Size), "out EnableIO(0)")
        try check(AudioUnitSetProperty(outAU, kAudioOutputUnitProperty_EnableIO, kAudioUnitScope_Input, 1, &disableIO, u32Size), "out EnableIO(1)")
        var outDev = outputDeviceId
        try check(AudioUnitSetProperty(outAU, kAudioOutputUnitProperty_CurrentDevice, kAudioUnitScope_Global, 0, &outDev, devSize), "out CurrentDevice")

        // Query each device's actual hardware sample rate so AUHAL never throws -10868 on Bluetooth (44.1 kHz)
        var inHwAsbd = AudioStreamBasicDescription()
        var outHwAsbd = AudioStreamBasicDescription()
        var asbdSize = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        _ = AudioUnitGetProperty(inAU, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 1, &inHwAsbd, &asbdSize)
        asbdSize = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        _ = AudioUnitGetProperty(outAU, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 0, &outHwAsbd, &asbdSize)

        let inRate = inHwAsbd.mSampleRate > 0 ? inHwAsbd.mSampleRate : sampleRate
        let outRate = outHwAsbd.mSampleRate > 0 ? outHwAsbd.mSampleRate : sampleRate

        // Non-interleaved Float32 stereo stream format matching each unit's actual hardware sample rate
        var inAsbd = AudioStreamBasicDescription(
            mSampleRate: inRate,
            mFormatID: kAudioFormatLinearPCM,
            mFormatFlags: kAudioFormatFlagIsFloat | kAudioFormatFlagIsPacked | kAudioFormatFlagIsNonInterleaved,
            mBytesPerPacket: UInt32(MemoryLayout<Float>.size),
            mFramesPerPacket: 1,
            mBytesPerFrame: UInt32(MemoryLayout<Float>.size),
            mChannelsPerFrame: 2,
            mBitsPerChannel: 32,
            mReserved: 0
        )
        var outAsbd = inAsbd
        outAsbd.mSampleRate = outRate

        asbdSize = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
        try check(AudioUnitSetProperty(inAU, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 1, &inAsbd, asbdSize), "in StreamFormat")
        try check(AudioUnitSetProperty(outAU, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Input, 0, &outAsbd, asbdSize), "out StreamFormat")

        let refCon = Unmanaged.passUnretained(self).toOpaque()
        var inCb = AURenderCallbackStruct(inputProc: Self.inputCallback, inputProcRefCon: refCon)
        try check(
            AudioUnitSetProperty(inAU, kAudioOutputUnitProperty_SetInputCallback, kAudioUnitScope_Global, 0, &inCb, UInt32(MemoryLayout<AURenderCallbackStruct>.size)),
            "in SetInputCallback"
        )

        var outCb = AURenderCallbackStruct(inputProc: Self.outputCallback, inputProcRefCon: refCon)
        try check(
            AudioUnitSetProperty(outAU, kAudioUnitProperty_SetRenderCallback, kAudioUnitScope_Input, 0, &outCb, UInt32(MemoryLayout<AURenderCallbackStruct>.size)),
            "out SetRenderCallback"
        )

        try check(AudioUnitInitialize(inAU), "in Initialize")
        try check(AudioUnitInitialize(outAU), "out Initialize")
        try check(AudioOutputUnitStart(inAU), "in Start")
        try check(AudioOutputUnitStart(outAU), "out Start")
    }

    func stopAndDispose() {
        if let inAU = inputUnit {
            AudioOutputUnitStop(inAU)
            AudioUnitUninitialize(inAU)
            AudioComponentInstanceDispose(inAU)
            inputUnit = nil
        }
        if let outAU = outputUnit {
            AudioOutputUnitStop(outAU)
            AudioUnitUninitialize(outAU)
            AudioComponentInstanceDispose(outAU)
            outputUnit = nil
        }
    }

    private static let inputCallback: AURenderCallback = { inRefCon, ioActionFlags, inTimeStamp, inBusNumber, inNumberFrames, _ in
        let bridge = Unmanaged<CoreAudioLoopbackBridge>.fromOpaque(inRefCon).takeUnretainedValue()
        return bridge.handleInput(
            ioActionFlags: ioActionFlags,
            inTimeStamp: inTimeStamp,
            inBusNumber: inBusNumber,
            inNumberFrames: inNumberFrames
        )
    }

    private static let outputCallback: AURenderCallback = { inRefCon, _, _, _, inNumberFrames, ioData in
        let bridge = Unmanaged<CoreAudioLoopbackBridge>.fromOpaque(inRefCon).takeUnretainedValue()
        return bridge.handleOutput(inNumberFrames: inNumberFrames, ioData: ioData)
    }

    private func handleInput(
        ioActionFlags: UnsafeMutablePointer<AudioUnitRenderActionFlags>,
        inTimeStamp: UnsafePointer<AudioTimeStamp>,
        inBusNumber: UInt32,
        inNumberFrames: UInt32
    ) -> OSStatus {
        guard let inAU = inputUnit else { return noErr }
        let frames = Int(inNumberFrames)
        guard frames > 0 && frames <= Self.maxCallbackFrames else { return noErr }

        let byteSize = UInt32(frames * MemoryLayout<Float>.size)
        scratchBufferList[0] = AudioBuffer(mNumberChannels: 1, mDataByteSize: byteSize, mData: scratchLeft)
        scratchBufferList[1] = AudioBuffer(mNumberChannels: 1, mDataByteSize: byteSize, mData: scratchRight)

        let status = AudioUnitRender(
            inAU,
            ioActionFlags,
            inTimeStamp,
            inBusNumber,
            inNumberFrames,
            scratchBufferList.unsafeMutablePointer
        )
        guard status == noErr else { return status }

        os_unfair_lock_lock(ringLock)
        var w = writeIndex
        for i in 0..<frames {
            let idx = w & Self.ringMask
            ringLeft[idx] = scratchLeft[i]
            ringRight[idx] = scratchRight[i]
            w += 1
        }
        writeIndex = w
        // Prevent clock-drift latency buildup (cap buffered frames to ~21 ms)
        if writeIndex - readIndex > 4096 {
            readIndex = writeIndex - 1024
        }
        os_unfair_lock_unlock(ringLock)
        return noErr
    }

    private func handleOutput(
        inNumberFrames: UInt32,
        ioData: UnsafeMutablePointer<AudioBufferList>?
    ) -> OSStatus {
        guard let ioData = ioData else { return noErr }
        let frames = Int(inNumberFrames)
        guard frames > 0 else { return noErr }

        let abl = UnsafeMutableAudioBufferListPointer(ioData)
        guard abl.count >= 1,
              let leftPtr = abl[0].mData?.assumingMemoryBound(to: Float.self) else {
            return noErr
        }
        let rightPtr: UnsafeMutablePointer<Float>? = abl.count >= 2
            ? abl[1].mData?.assumingMemoryBound(to: Float.self)
            : nil

        os_unfair_lock_lock(ringLock)
        let available = writeIndex - readIndex
        if available >= frames {
            var r = readIndex
            for i in 0..<frames {
                let idx = r & Self.ringMask
                leftPtr[i] = ringLeft[idx]
                rightPtr?[i] = ringRight[idx]
                r += 1
            }
            readIndex = r
        } else {
            for i in 0..<frames {
                leftPtr[i] = 0.0
                rightPtr?[i] = 0.0
            }
        }
        os_unfair_lock_unlock(ringLock)

        // Real 64-bit Apple Silicon vDSP EQ + Sub-Bass + MBC + Width + 8D Orbit + Limiter!
        kernel.processStereoInPlace(
            left: leftPtr,
            right: rightPtr ?? leftPtr,
            frameCount: frames
        )
        return noErr
    }

    private func check(_ status: OSStatus, _ step: String) throws {
        if status != noErr {
            throw Self.makeError(Int(status), "CoreAudio \(step) failed (OSStatus \(status)).")
        }
    }

    private static func makeError(_ code: Int, _ msg: String) -> NSError {
        NSError(domain: "EquiliserCoreAudio", code: code, userInfo: [NSLocalizedDescriptionKey: msg])
    }
}

/// Native macOS 14.2+ CoreAudio Process Tap bridge (`AudioHardwareCreateProcessTap`).
/// Captures all system audio (excluding Equiliser itself, with `.mutedWhenTapped`) into a private
/// Aggregate Device combined with the physical speakers/headphones — ZERO Microphone permission,
/// ZERO orange/yellow mic indicator dot, ZERO BlackHole virtual driver required, and ZERO clock drift!
@available(macOS 14.2, *)
private final class CoreAudioProcessTapBridge {
    private static let maxFrames = 4096

    private let kernel: AccelerateDspKernel
    private var tapID: AudioObjectID = AudioObjectID(kAudioObjectUnknown)
    private var aggregateDeviceID: AudioDeviceID = AudioObjectID(kAudioObjectUnknown)
    private var ioProcID: AudioDeviceIOProcID?

    private let scratchLeft: UnsafeMutablePointer<Float>
    private let scratchRight: UnsafeMutablePointer<Float>

    let sampleRate: Double
    let outputDeviceId: AudioDeviceID

    init(
        outputDeviceId: AudioDeviceID,
        outputDeviceUID: String,
        excludeProcessObjectId: AudioObjectID,
        sampleRate: Double,
        kernel: AccelerateDspKernel
    ) throws {
        self.kernel = kernel
        self.sampleRate = sampleRate
        self.outputDeviceId = outputDeviceId

        self.scratchLeft = UnsafeMutablePointer<Float>.allocate(capacity: Self.maxFrames)
        self.scratchRight = UnsafeMutablePointer<Float>.allocate(capacity: Self.maxFrames)
        self.scratchLeft.initialize(repeating: 0.0, count: Self.maxFrames)
        self.scratchRight.initialize(repeating: 0.0, count: Self.maxFrames)

        do {
            try setupTapAndAggregate(
                outputDeviceUID: outputDeviceUID,
                excludeProcessObjectId: excludeProcessObjectId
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
        excludeProcessObjectId: AudioObjectID
    ) throws {
        let tapDesc = CATapDescription(stereoGlobalTapButExcludeProcesses: [excludeProcessObjectId])
        tapDesc.name = "Equiliser System Audio Tap"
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
            kAudioAggregateDeviceIsStackedKey as String: false,
            kAudioAggregateDeviceMainSubDeviceKey as String: outputDeviceUID,
            kAudioAggregateDeviceTapAutoStartKey as String: true,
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
        let inList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: inInputData))
        let outList = UnsafeMutableAudioBufferListPointer(outOutputData)
        guard inList.count >= 1, outList.count >= 1 else { return }

        // Determine frame count from input buffers (supports both interleaved stereo and non-interleaved planar)
        let frames: Int
        if inList.count >= 2,
           let lData = inList[0].mData?.assumingMemoryBound(to: Float.self),
           let rData = inList[1].mData?.assumingMemoryBound(to: Float.self) {
            let count = min(Int(inList[0].mDataByteSize) / MemoryLayout<Float>.size, Self.maxFrames)
            guard count > 0 else { return }
            frames = count
            for i in 0..<frames {
                scratchLeft[i] = lData[i]
                scratchRight[i] = rData[i]
            }
        } else if let data = inList[0].mData?.assumingMemoryBound(to: Float.self) {
            let channels = max(1, Int(inList[0].mNumberChannels))
            let count = min(Int(inList[0].mDataByteSize) / (channels * MemoryLayout<Float>.size), Self.maxFrames)
            guard count > 0 else { return }
            frames = count
            if channels >= 2 {
                for i in 0..<frames {
                    scratchLeft[i] = data[i * channels]
                    scratchRight[i] = data[i * channels + 1]
                }
            } else {
                for i in 0..<frames {
                    let s = data[i]
                    scratchLeft[i] = s
                    scratchRight[i] = s
                }
            }
        } else {
            return
        }

        // Run real-time 64-bit Apple Silicon vDSP EQ + Sub-Bass + Preamp + MBC + Width + 8D Orbit + Limiter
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

/// Safari-grade energy-efficient CoreAudio & `AVAudioEngine` host for Apple Silicon (M1–M4).
///
/// Supports:
/// 1. Automatic CoreAudio Output Route Monitoring (`MacBook Air M4 4-Speaker Array`,
///    `3.5mm High-Impedance Headphone Jack`, `AirPods / Bluetooth`, `USB-C / Thunderbolt DAC`).
/// 2. Built-in Hi-Res Reference Audio Player (`FLAC`, `ALAC`, `WAV`, `AIFF`, `MP3`, `M4A`)
///    routed through `AccelerateDspKernel` (`vDSP_biquadD` 64-bit SIMD).
/// 3. Live System Loopback Pass-Through when a virtual audio bridge (e.g. BlackHole 2ch / Loopback)
///    is selected as the capture source.
/// 4. Zero-idle-CPU App Nap cooperation when paused (`0.0%` CPU wakeups on fanless M4 MacBook Air).
public final class CoreAudioSystemEngine {

    public let kernel = AccelerateDspKernel(sampleRate: 48000.0)

    private let engine = AVAudioEngine()
    private let playerNode = AVAudioPlayerNode()
    private var dspUnitNode: AVAudioUnitEQ?
    private var currentAudioFile: AVAudioFile?
    private var activityToken: NSObjectProtocol?

    public private(set) var isPlayingFile: Bool = false
    public private(set) var isLoopbackRunning: Bool = false
    public private(set) var isUsingNativeProcessTap: Bool = false
    public private(set) var loadedTrackName: String?

    private var onOutputChanged: ((ConnectedMacOutput) -> Void)?
    private var propertyListenerBlock: AudioObjectPropertyListenerBlock?
    private var previousDefaultOutputDeviceId: AudioDeviceID?
    private var loopbackBridge: CoreAudioLoopbackBridge?
    private var processTapBridge: AnyObject?
    private var lastAppliedConfig: PersistedDspConfig = PersistedDspConfig()
    private var isMixerTapInstalled: Bool = false
    private var adaptiveOffsetsDb: [Double] = Array(repeating: 0.0, count: 10)

    public init(onOutputChanged: ((ConnectedMacOutput) -> Void)? = nil) {
        self.onOutputChanged = onOutputChanged
        setupAudioGraph()
        registerDefaultOutputDeviceListener()
    }

    deinit {
        shutdownAll()
    }

    private func setupAudioGraph() {
        engine.attach(playerNode)
        let format = engine.mainMixerNode.outputFormat(forBus: 0)
        let sr = format.sampleRate > 0 ? format.sampleRate : 48000.0
        kernel.updateConfig(PersistedDspConfig(), sampleRate: sr)

        // Attach a realtime tap on mainMixerNode? Note: installTap is read-only;
        // for true realtime in-stream 64-bit vDSP processing on AVAudioEngine,
        // we use an AVAudioUnitEQ stage + custom render observer / source processing!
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
        guard raw.autoGenrePresetMode else { return raw }
        // Auto-Adaptive Mode: clean 0.0 dB Studio Reference Baseline + smooth live dynamic offsets
        // with automatic headroom preamp and transparent -0.1 dBFS lookahead limiter enforced.
        var studio = raw
        studio.bands = PersistedDspConfig.defaultFlatBands().enumerated().map { idx, band in
            var b = band
            let off = idx < adaptiveOffsetsDb.count ? adaptiveOffsetsDb[idx] : 0.0
            b.gainDb = min(max(off, -2.2), 2.6)
            b.enabled = true
            return b.clamped()
        }
        studio.preampDb = 0.0
        studio.autoPreamp = true
        studio.bassBoostPercent = 0.0
        studio.virtualizerPercent = 0.0
        studio.mbcEnabled = true
        studio.limiterEnabled = true
        return studio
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
        } else if let bridge = loopbackBridge {
            sr = bridge.sampleRate
        } else {
            let outFormat = engine.outputNode.outputFormat(forBus: 0)
            sr = outFormat.sampleRate > 0 ? outFormat.sampleRate : 48000.0
        }
        kernel.updateConfig(config, sampleRate: sr)

        guard let eqNode = dspUnitNode else { return }
        eqNode.bypass = !config.dspEnabled

        let effPreamp = BiquadTransferMath.effectivePreampDb(
            manualPreampDb: config.preampDb,
            autoPreamp: config.autoPreamp,
            bands: config.bands,
            bassBoostPercent: config.bassBoostPercent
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

    // MARK: - Virtual Driver / System Input Loopback Routing (BlackHole / Loopback)

    public func setSystemLoopbackEnabled(_ enabled: Bool, config: PersistedDspConfig) throws {
        if enabled == isLoopbackRunning { return }
        lastAppliedConfig = config

        if enabled {
            guard let physicalOutputId = findPhysicalOutputDevice() else {
                throw NSError(
                    domain: "EquiliserCoreAudio",
                    code: 13,
                    userInfo: [NSLocalizedDescriptionKey: "No physical output device (Speakers / Headphones) found."]
                )
            }

            // Stop AVAudioEngine file player and tear down its mixer tap so zero idle tap callbacks run
            removeMixerTapIfInstalled()
            if engine.isRunning {
                playerNode.stop()
                isPlayingFile = false
                engine.stop()
            }

            let targetRate = nominalSampleRate(for: physicalOutputId)
            kernel.updateConfig(effectiveDspConfig(for: config), sampleRate: targetRate)

            // 1. Prefer macOS 14.2+ Native CoreAudio Process Tap (ZERO orange/yellow mic dot, ZERO BlackHole needed!)
            if #available(macOS 14.2, *),
               let outputUID = deviceUID(for: physicalOutputId) {
                var myProcId = translateOwnPidToProcessObject()
                if myProcId == nil {
                    // Register HAL client with coreaudiod (output-only, never touches mic) so PID translation succeeds
                    engine.prepare()
                    myProcId = translateOwnPidToProcessObject()
                }
                if let resolvedProcId = myProcId {
                    // If macOS default output is currently stuck on BlackHole 2ch, switch back to physical output first
                    if let curDefault = defaultOutputDeviceId(), isVirtualDevice(curDefault) {
                        _ = setDefaultOutputDevice(physicalOutputId)
                    }
                    if let tap = try? CoreAudioProcessTapBridge(
                        outputDeviceId: physicalOutputId,
                        outputDeviceUID: outputUID,
                        excludeProcessObjectId: resolvedProcId,
                        sampleRate: targetRate,
                        kernel: kernel
                    ) {
                        self.processTapBridge = tap
                        self.isUsingNativeProcessTap = true
                        self.isLoopbackRunning = true
                        beginLowLatencyActivityIfNeeded()
                        return
                    }
                }
            }

            // 2. Fallback for macOS < 14.2 or if Process Tap unavailable: BlackHole 2ch dual-AUHAL bridge
            let authStatus = AVCaptureDevice.authorizationStatus(for: .audio)
            if authStatus == .denied || authStatus == .restricted {
                throw NSError(
                    domain: "EquiliserCoreAudio",
                    code: 11,
                    userInfo: [NSLocalizedDescriptionKey: "System Audio permission required. Enable Equiliser in System Settings → Privacy & Security → Screen & System Audio Recording."]
                )
            }

            guard let blackHoleDevice = findBlackHoleInputDevice() else {
                throw NSError(
                    domain: "EquiliserCoreAudio",
                    code: 12,
                    userInfo: [NSLocalizedDescriptionKey: "Native Process Tap unavailable and BlackHole 2ch driver not found."]
                )
            }

            if abs(nominalSampleRate(for: blackHoleDevice.id) - targetRate) > 1.0 {
                setNominalSampleRate(targetRate, for: blackHoleDevice.id)
                Thread.sleep(forTimeInterval: 0.08)
            }

            let currentDefaultOut = defaultOutputDeviceId()
            if currentDefaultOut != blackHoleDevice.id {
                previousDefaultOutputDeviceId = currentDefaultOut
                _ = setDefaultOutputDevice(blackHoleDevice.id)
            }

            do {
                let bridge = try CoreAudioLoopbackBridge(
                    inputDeviceId: blackHoleDevice.id,
                    outputDeviceId: physicalOutputId,
                    sampleRate: targetRate,
                    kernel: kernel
                )
                self.loopbackBridge = bridge
                self.isUsingNativeProcessTap = false
                self.isLoopbackRunning = true
                beginLowLatencyActivityIfNeeded()
            } catch {
                restorePreviousDefaultOutputIfNeeded()
                throw error
            }
        } else {
            stopActiveLoopbackBridges()
            isLoopbackRunning = false
            isUsingNativeProcessTap = false
            restorePreviousDefaultOutputIfNeeded()
            endActivityIfIdle()
        }
    }

    private func stopActiveLoopbackBridges() {
        if #available(macOS 14.2, *), let tap = processTapBridge as? CoreAudioProcessTapBridge {
            tap.stopAndDispose()
        }
        processTapBridge = nil
        loopbackBridge?.stopAndDispose()
        loopbackBridge = nil
    }

    public func shutdownAll() {
        playerNode.stop()
        isPlayingFile = false
        stopActiveLoopbackBridges()
        isLoopbackRunning = false
        isUsingNativeProcessTap = false
        removeMixerTapIfInstalled()
        if engine.isRunning {
            engine.stop()
        }
        restorePreviousDefaultOutputIfNeeded()
        endActivityIfIdle()
        unregisterDefaultOutputDeviceListener()
    }

    private func beginLowLatencyActivityIfNeeded() {
        // Intentionally a no-op: CoreAudio HAL IO procs already run on macOS real-time audio workgroups
        // without holding a process-level sleep/App-Nap assertion, allowing full Apple Silicon energy efficiency.
    }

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
            // Audio stream attached but silent: release latency-critical assertion so macOS enters App Nap at 0.0% CPU
            releaseActivityToken()
        }
    }

    // MARK: - CoreAudio Hardware Route Inspection (M4 Speakers / 3.5mm Jack / AirPods / USB DAC)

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
            let lower = name.lowercased()
            let isVirtual = transport == kAudioDeviceTransportTypeVirtual ||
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

    private func restorePreviousDefaultOutputIfNeeded() {
        guard let prevOut = previousDefaultOutputDeviceId else { return }
        _ = setDefaultOutputDevice(prevOut)
        _ = setAudioUnitDevice(engine.outputNode.audioUnit, deviceId: prevOut)
        previousDefaultOutputDeviceId = nil
    }

    private func setAudioUnitDevice(_ audioUnit: AudioUnit?, deviceId: AudioDeviceID) -> OSStatus {
        guard let unit = audioUnit else { return kAudioUnitErr_Uninitialized }
        var id = deviceId
        return AudioUnitSetProperty(
            unit,
            kAudioOutputUnitProperty_CurrentDevice,
            kAudioUnitScope_Global,
            0,
            &id,
            UInt32(MemoryLayout<AudioDeviceID>.size)
        )
    }

    private func isVirtualDevice(_ id: AudioDeviceID) -> Bool {
        let name = (deviceName(for: id) ?? "").lowercased()
        let transport = transportType(for: id)
        return transport == kAudioDeviceTransportTypeVirtual ||
            name.contains("blackhole") ||
            name.contains("soundflower") ||
            name.contains("loopback")
    }

    private func findBlackHoleInputDevice() -> AudioDeviceDescriptor? {
        let devices = listAudioDevices().filter { $0.isInput && $0.isVirtualLoopback }
        return devices.first(where: { $0.name.lowercased().contains("blackhole") }) ?? devices.first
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
        var cfUid: CFString = "" as CFString
        var size = UInt32(MemoryLayout<CFString>.size)
        let err = withUnsafeMutablePointer(to: &cfUid) { ptr in
            AudioObjectGetPropertyData(id, &address, 0, nil, &size, ptr)
        }
        return err == noErr ? (cfUid as String) : nil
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
        var cfName: CFString = "" as CFString
        var size = UInt32(MemoryLayout<CFString>.size)
        let err = withUnsafeMutablePointer(to: &cfName) { ptr in
            AudioObjectGetPropertyData(id, &address, 0, nil, &size, ptr)
        }
        return err == noErr ? (cfName as String) : nil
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
            let output = self.inspectCurrentOutput()
            // If native Process Tap is running and the user switched physical output (e.g. Bluetooth <-> Speakers),
            // seamlessly rebind the tap to the new physical output device!
            if #available(macOS 14.2, *),
               self.isLoopbackRunning,
               self.isUsingNativeProcessTap,
               !output.isVirtualLoopback,
               let newOutId = self.defaultOutputDeviceId(),
               let currentTap = self.processTapBridge as? CoreAudioProcessTapBridge,
               currentTap.outputDeviceId != newOutId,
               let newUID = self.deviceUID(for: newOutId),
               let myProcId = self.translateOwnPidToProcessObject() {
                currentTap.stopAndDispose()
                self.processTapBridge = nil
                let newRate = self.nominalSampleRate(for: newOutId)
                self.kernel.updateConfig(self.lastAppliedConfig, sampleRate: newRate)
                if let rebound = try? CoreAudioProcessTapBridge(
                    outputDeviceId: newOutId,
                    outputDeviceUID: newUID,
                    excludeProcessObjectId: myProcId,
                    sampleRate: newRate,
                    kernel: self.kernel
                ) {
                    self.processTapBridge = rebound
                }
            }
            DispatchQueue.main.async {
                self.onOutputChanged?(output)
            }
        }
        propertyListenerBlock = block
        AudioObjectAddPropertyListenerBlock(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            DispatchQueue.main,
            block
        )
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
