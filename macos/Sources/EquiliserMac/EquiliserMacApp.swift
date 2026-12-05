import AppKit
import Combine
import Darwin
import Security
import SwiftUI

#if !DEBUG
private enum BundleIntegrityVerifier {
    private typealias PtraceFn = @convention(c) (CInt, pid_t, UnsafeMutablePointer<Int8>?, CInt) -> CInt
    private static let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
    private static let ptDenyAttach: CInt = 31

    static func enforce() {
        if let sym = dlsym(rtldDefault, "ptrace") {
            let fn = unsafeBitCast(sym, to: PtraceFn.self)
            _ = fn(ptDenyAttach, 0, nil, 0)
        }
        if isTraced() || !hasValidSignature() {
            _exit(1)
        }
    }

    private static func isTraced() -> Bool {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, UInt32(mib.count), &info, &size, nil, 0) == 0 else { return false }
        return (info.kp_proc.p_flag & P_TRACED) != 0
    }

    private static func hasValidSignature() -> Bool {
        var selfCode: SecCode?
        guard SecCodeCopySelf(SecCSFlags(), &selfCode) == errSecSuccess,
              let code = selfCode else {
            return false
        }
        return SecCodeCheckValidity(code, SecCSFlags(), nil) == errSecSuccess
    }
}
#endif

@MainActor
final class EquiliserAppDelegate: NSObject, NSApplicationDelegate {
    weak var store: EquiliserStore?
    let bezelGlowController = MacBezelEdgeGlowController()
    private var cancellables = Set<AnyCancellable>()
    private var closeObserver: NSObjectProtocol?
    private var sleepObserver: NSObjectProtocol?
    private var wakeObserver: NSObjectProtocol?
    private var lockObserver: NSObjectProtocol?
    private var unlockObserver: NSObjectProtocol?
    private var occlusionObserver: NSObjectProtocol?
    private var minimizeObserver: NSObjectProtocol?
    private var deminiaturizeObserver: NSObjectProtocol?
    private var cmdQMonitor: Any?

    func bind(store: EquiliserStore) {
        guard self.store == nil else { return }
        self.store = store
        Publishers.CombineLatest(store.$config, store.visualizerModel.$frame)
            .receive(on: RunLoop.main)
            .sink { [weak self] cfg, frame in
                guard cfg.edgeLightingEnabled && cfg.edgeOverlayOverOtherApps else {
                    self?.bezelGlowController.detach()
                    return
                }
                self?.bezelGlowController.sync(config: cfg, frame: frame)
            }
            .store(in: &cancellables)

        occlusionObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didChangeOcclusionStateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.store?.refreshUiActivityState() }
        }
        minimizeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willMiniaturizeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.store?.refreshUiActivityState() }
        }
        deminiaturizeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.didDeminiaturizeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.store?.refreshUiActivityState() }
        }

        let wsCenter = NSWorkspace.shared.notificationCenter
        sleepObserver = wsCenter.addObserver(
            forName: NSWorkspace.screensDidSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.bezelGlowController.setDisplayAwake(false)
                self?.store?.setDisplayAwake(false)
            }
        }
        wakeObserver = wsCenter.addObserver(
            forName: NSWorkspace.screensDidWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.bezelGlowController.setDisplayAwake(true)
                self?.store?.setDisplayAwake(true)
            }
        }

        let distCenter = DistributedNotificationCenter.default()
        lockObserver = distCenter.addObserver(
            forName: Notification.Name("com.apple.screenIsLocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.bezelGlowController.setDisplayAwake(false)
                self?.store?.setDisplayAwake(false)
            }
        }
        unlockObserver = distCenter.addObserver(
            forName: Notification.Name("com.apple.screenIsUnlocked"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.bezelGlowController.setDisplayAwake(true)
                self?.store?.setDisplayAwake(true)
            }
        }

        closeObserver = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification,
            object: nil,
            queue: .main
        ) { [weak self] note in
            Task { @MainActor in
                guard let self = self,
                      let store = self.store,
                      let closingWindow = note.object as? NSWindow,
                      closingWindow.canBecomeMain,
                      closingWindow.sheetParent == nil else { return }
                if store.config.permanentBackgroundMode {
                    let remainingStudioWindows = NSApp.windows.filter { win in
                        win !== closingWindow && win.isVisible && win.canBecomeMain && win.sheetParent == nil
                    }
                    if remainingStudioWindows.isEmpty {
                        NSApp.setActivationPolicy(.accessory)
                    }
                }
            }
        }

        cmdQMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if flags == .command && event.charactersIgnoringModifiers?.lowercased() == "q" {
                if self?.store?.config.permanentBackgroundMode == true {
                    for win in NSApp.windows where win.isVisible && win.canBecomeMain {
                        win.close()
                    }
                    NSApp.setActivationPolicy(.accessory)
                    return nil
                }
            }
            return event
        }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        NSApp.setActivationPolicy(.regular)
        for win in NSApp.windows where win.canBecomeMain {
            win.makeKeyAndOrderFront(nil)
        }
        NSApp.activate()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        guard let store = store else { return true }
        return !store.config.permanentBackgroundMode
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let obs = closeObserver {
            NotificationCenter.default.removeObserver(obs)
            closeObserver = nil
        }
        let wsCenter = NSWorkspace.shared.notificationCenter
        if let obs = sleepObserver { wsCenter.removeObserver(obs); sleepObserver = nil }
        if let obs = wakeObserver { wsCenter.removeObserver(obs); wakeObserver = nil }
        let distCenter = DistributedNotificationCenter.default()
        if let obs = lockObserver { distCenter.removeObserver(obs); lockObserver = nil }
        if let obs = unlockObserver { distCenter.removeObserver(obs); unlockObserver = nil }
        if let obs = occlusionObserver { NotificationCenter.default.removeObserver(obs); occlusionObserver = nil }
        if let obs = minimizeObserver { NotificationCenter.default.removeObserver(obs); minimizeObserver = nil }
        if let obs = deminiaturizeObserver { NotificationCenter.default.removeObserver(obs); deminiaturizeObserver = nil }
        if let monitor = cmdQMonitor {
            NSEvent.removeMonitor(monitor)
            cmdQMonitor = nil
        }
        bezelGlowController.detach()
        store?.shutdownForTermination()
    }
}

@main
struct EquiliserMacApp: App {
    @NSApplicationDelegateAdaptor(EquiliserAppDelegate.self) private var appDelegate
    @StateObject private var store = EquiliserStore()

    init() {
        #if !DEBUG
        BundleIntegrityVerifier.enforce()
        #endif
    }

    var body: some Scene {
        Window("Equiliser DSP — Apple Silicon M-Series", id: "studio") {
            SafariTranslucentMainView(store: store)
                .frame(minWidth: 980, minHeight: 680)
                .onAppear {
                    appDelegate.bind(store: store)
                    NSApp.setActivationPolicy(.regular)
                    NSApp.activate()
                }
        }
        .windowStyle(.hiddenTitleBar)

        MenuBarExtra(
            "Equiliser DSP",
            systemImage: store.config.dspEnabled ? "waveform.circle.fill" : "waveform.circle",
            isInserted: Binding(
                get: { store.config.permanentBackgroundMode },
                set: { newValue in
                    guard store.config.permanentBackgroundMode != newValue else { return }
                    DispatchQueue.main.async {
                        store.setKeepAliveInMenuBar(newValue)
                    }
                }
            )
        ) {
            StatsMenuBarPopoverView(store: store)
        }
        .menuBarExtraStyle(.window)
    }
}

private struct StatsMenuBarPopoverView: View {
    @ObservedObject var store: EquiliserStore
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        let tokens = store.themeTokens
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("EQUILISER DSP")
                        .font(.system(size: 13, weight: .heavy, design: .rounded))
                    Text("\(store.connectedOutput.deviceName) • \(Int(store.connectedOutput.sampleRateHz / 1000)) kHz")
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Text(store.isAutoIdleSleeping ? "Auto-Sleep" : (store.isAppNapActive ? "0.0% Idle" : "vDSP 64-bit"))
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(tokens.accentSecondary.opacity(0.18)))
                    .foregroundStyle(tokens.accentSecondary)
            }

            Toggle("Master DSP Equalizer Active", isOn: Binding(
                get: { store.config.dspEnabled },
                set: { store.setDspEnabled($0) }
            ))
            .toggleStyle(.switch)
            .font(.system(size: 12, weight: .semibold))

            if #available(macOS 14.2, *) {
                Toggle("Driverless System DSP Active", isOn: Binding(
                    get: { store.isSystemLoopbackActive },
                    set: { _ in store.toggleSystemLoopback() }
                ))
                .toggleStyle(.switch)
                .font(.system(size: 12, weight: .semibold))
            }

            Toggle("Auto-Adaptive EQ (Studio)", isOn: Binding(
                get: { store.config.autoGenrePresetMode },
                set: { store.setAutoGenrePresetMode($0) }
            ))
            .toggleStyle(.switch)
            .font(.system(size: 11.5, weight: .medium))

            HStack {
                Text(store.config.autoGenrePresetMode ? "Adaptive" : "Preset")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Text(store.config.autoGenrePresetMode ? store.adaptiveModeLabel : (store.activePreset?.name ?? "Custom"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(tokens.accentPrimary)
            }

            HStack(spacing: 6) {
                ForEach(MacBuiltInPresets.all.prefix(4)) { preset in
                    let sel = preset.id == store.config.activePresetId
                    Button {
                        store.selectPreset(preset.id)
                    } label: {
                        Text(preset.name.components(separatedBy: " (").first ?? preset.name)
                            .font(.system(size: 10, weight: sel ? .bold : .medium))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 4)
                            .background(
                                Capsule().fill(sel ? tokens.accentPrimary.opacity(0.22) : Color.secondary.opacity(0.12))
                            )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 6) {
                Text("Theme:")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Picker("Theme", selection: Binding(
                    get: { store.config.backgroundTheme },
                    set: { store.setBackgroundTheme($0) }
                )) {
                    ForEach(AppBackgroundTheme.allCases) { theme in
                        Text(theme.shortLabel).tag(theme)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
            }

            Divider()

            VStack(alignment: .leading, spacing: 6) {
                Toggle("Keep running in Menu Bar", isOn: Binding(
                    get: { store.config.permanentBackgroundMode },
                    set: { store.setKeepAliveInMenuBar($0) }
                ))
                .font(.system(size: 11.5))

                Toggle("Launch at Login", isOn: Binding(
                    get: { store.config.launchAtLogin },
                    set: { store.setLaunchAtLogin($0) }
                ))
                .font(.system(size: 11.5))
            }

            Divider()

            HStack {
                Button {
                    NSApp.setActivationPolicy(.regular)
                    openWindow(id: "studio")
                    NSApp.activate()
                } label: {
                    Label("Open Studio", systemImage: "slider.horizontal.3")
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .buttonStyle(.borderedProminent)
                .tint(tokens.accentPrimary)

                Button("? Quick Guide") {
                    NSApp.setActivationPolicy(.regular)
                    openWindow(id: "studio")
                    store.openSetupGuide()
                    NSApp.activate()
                }
                .font(.system(size: 11))

                Spacer()

                Button("Quit") {
                    NSApplication.shared.terminate(nil)
                }
                .font(.system(size: 11.5))
            }
        }
        .padding(14)
        .frame(width: 310)
    }
}
