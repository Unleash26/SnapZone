import AppKit
import SwiftUI

final class SettingsWindowController: NSWindowController {
    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 540, height: 420),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false
        )
        window.title = "SnapLayout Settings"
        window.center()
        window.setFrameAutosaveName("SettingsWindow")
        window.toolbarStyle = .preference
        window.contentView = NSHostingView(
            rootView: SettingsView().environmentObject(AppConfig.shared)
        )
        self.init(window: window)
    }
}
