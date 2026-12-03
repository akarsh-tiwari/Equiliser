import AppKit
import SwiftUI

@main
struct EquiliserMenuBarApp: App {
    @StateObject private var viewModel = MenuBarViewModel()

    init() {
        NSApplication.shared.setActivationPolicy(.accessory)
    }

    var body: some Scene {
        MenuBarExtra("Equiliser Pro", systemImage: "slider.vertical.3") {
            MenuBarPopoverView(viewModel: viewModel)
        }
        .menuBarExtraStyle(.window)
    }
}
