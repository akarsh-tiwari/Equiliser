import AppKit
import SwiftUI

/// Optional click-through full-screen Liquid Retina bezel border light for M-Series MacBooks.
/// Attaches ONLY while audio is actively playing AND user enabled `edgeOverlayOverOtherApps`;
/// detaches immediately on pause or window close so zero background windows linger.
@MainActor
public final class MacBezelEdgeGlowController {

    private var overlayPanel: NSPanel?
    private var hostingView: NSHostingView<MacEdgeGlowBorderView>?

    public init() {}

    public func sync(config: PersistedDspConfig, frame: VisualizerFrame) {
        let shouldShow = config.edgeLightingEnabled &&
            config.edgeOverlayOverOtherApps &&
            frame.isAudioActive

        guard shouldShow, let screen = NSScreen.main else {
            detach()
            return
        }

        if overlayPanel == nil {
            createPanel(for: screen, config: config, frame: frame)
        } else {
            overlayPanel?.setFrame(screen.frame, display: false)
            hostingView?.rootView = MacEdgeGlowBorderView(
                config: config,
                frame: frame,
                cornerRadius: 16
            )
        }
    }

    private func createPanel(for screen: NSScreen, config: PersistedDspConfig, frame: VisualizerFrame) {
        let panel = NSPanel(
            contentRect: screen.frame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        let root = MacEdgeGlowBorderView(config: config, frame: frame, cornerRadius: 16)
        let host = NSHostingView(rootView: root)
        host.frame = screen.frame
        panel.contentView = host
        panel.orderFrontRegardless()

        self.overlayPanel = panel
        self.hostingView = host
    }

    public func detach() {
        guard let panel = overlayPanel else { return }
        panel.orderOut(nil)
        panel.close()
        overlayPanel = nil
        hostingView = nil
    }
}
