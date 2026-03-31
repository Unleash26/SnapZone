import AppKit
import SwiftUI

final class OnboardingWindowController: NSWindowController {
    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 480),
            styleMask: [.titled, .closable],
            backing: .buffered, defer: false
        )
        window.title = "Welcome to SnapLayout"
        window.center()
        window.isMovableByWindowBackground = true
        window.contentView = NSHostingView(rootView: OnboardingView())
        self.init(window: window)
    }
}
