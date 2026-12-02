import AppKit
import Combine
import SwiftUI

@MainActor
final class EquiliserAppDelegate: NSObject, NSApplicationDelegate {
    weak var store: EquiliserStore?
    let bezelGlowController = MacBezelEdgeGlowController()
    private var cancellables = Set<AnyCancellable>()

    func bind(store: EquiliserStore) {
        guard self.store == nil else { return }
        self.store = store
        Publishers.CombineLatest(store.$config, store.$visualizerFrame)
            .receive(on: RunLoop.main)
            .sink { [weak self] cfg, frame in
                self?.bezelGlowController.sync(config: cfg, frame: frame)
            }
            .store(in: &cancellables)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        guard let store = store else { return true }
        // Closes completely when user closes window UNLESS Keep Alive in Menu Bar is enabled!
        return !store.config.permanentBackgroundMode
    }

    func applicationWillTerminate(_ notification: Notification) {
        bezelGlowController.detach()
        store?.shutdownForTermination()
    }
}

@main
struct EquiliserMacApp: App {
    @NSApplicationDelegateAdaptor(EquiliserAppDelegate.self) private var appDelegate
    @StateObject private var store = EquiliserStore()

    var body: some Scene {
        WindowGroup("Equiliser DSP — Apple Silicon M-Series") {
            SafariTranslucentMainView(store: store)
                .frame(minWidth: 980, minHeight: 680)
                .onAppear {
                    appDelegate.bind(store: store)
                }
        }
        .windowStyle(.hiddenTitleBar)

        MenuBarExtra(
            "Equiliser DSP",
            systemImage: store.config.dspEnabled ? "waveform.circle.fill" : "waveform.circle",
            isInserted: Binding(
                get: { store.config.permanentBackgroundMode },
                set: { store.setKeepAliveInMenuBar($0) }
            )
        ) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Equiliser DSP (M-Series)")
                    .font(.headline)
                Text(store.connectedOutput.deviceName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Divider()
                Toggle("DSP Active", isOn: Binding(
                    get: { store.config.dspEnabled },
                    set: { store.setDspEnabled($0) }
                ))
                Divider()
                ForEach(MacBuiltInPresets.all.prefix(8)) { preset in
                    Button {
                        store.selectPreset(preset.id)
                    } label: {
                        HStack {
                            if preset.id == store.config.activePresetId {
                                Image(systemName: "checkmark")
                            }
                            Text(preset.name)
                        }
                    }
                }
                Divider()
                Button("Quit Equiliser Completely") {
                    NSApplication.shared.terminate(nil)
                }
            }
            .padding(8)
        }
    }
}
