import AppKit
import SwiftUI

final class ZoneEditorWindowController: NSWindowController {
    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 960, height: 620),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: false
        )
        window.title = "Zone Editor — SnapLayout"
        window.center()
        window.setFrameAutosaveName("ZoneEditorWindow")
        window.minSize = NSSize(width: 720, height: 520)
        window.titlebarAppearsTransparent = false
        window.toolbarStyle = .unified

        let rootView = ZoneEditorView()
            .environmentObject(LayoutStore.shared)
            .environmentObject(AppConfig.shared)
        window.contentView = NSHostingView(rootView: rootView)
        self.init(window: window)
    }
}
