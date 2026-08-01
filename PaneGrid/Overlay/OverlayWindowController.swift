import AppKit
import SwiftUI

/// 画面最前面に常駐する透明なオーバーレイウィンドウ
final class OverlayWindowController: NSWindowController {
    static let shared = OverlayWindowController()

    private var overlayView: OverlayHostingView?
    private var hoveredZoneID: UUID? = nil
    private var currentLayout: Layout?

    private init() {
        let window = NSWindow(
            contentRect: .zero,
            styleMask: .borderless,
            backing: .buffered,
            defer: false
        )
        window.level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.maximumWindow)) - 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        window.isOpaque = false
        window.hasShadow = false
        window.backgroundColor = .clear
        window.ignoresMouseEvents = true
        window.alphaValue = 0

        super.init(window: window)
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: - Public API

    /// テスト表示（ゾーンエディタの「テスト」ボタン用）
    func show(layout: Layout) {
        currentLayout = layout
        setupIfNeeded(layout: layout)
        animateIn()
    }

    /// スナップ中表示
    func showForSnap() {
        // 通常スナップ時は常に「現在アクティブなレイアウト」を最優先で使う
        let layout = LayoutStore.shared.activeLayout ?? currentLayout ?? LayoutTemplates.half
        currentLayout = layout
        hoveredZoneID = nil
        // SnapEngine にも現在のレイアウトを渡す
        SnapEngine.shared.updateLayout(layout)
        setupIfNeeded(layout: layout)
        animateIn()
    }

    func hide() {
        hoveredZoneID = nil
        animateOut()
    }

    func highlightZone(id: UUID?) {
        hoveredZoneID = id
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.overlayView?.rootView = self.makeOverlayView()
        }
    }

    // MARK: - Private

    private func setupIfNeeded(layout: Layout) {
        guard let screen = targetScreen() else { return }
        // WindowMover と同じ visibleFrame を使い、表示したゾーンと実際の
        // スナップ先がメニューバー / Dock の分だけずれないようにする。
        let screenFrame = screen.visibleFrame

        if overlayView == nil {
            // 初回のみ生成
            window?.setFrame(screenFrame, display: false)
            let host = OverlayHostingView(rootView: makeOverlayView())
            host.frame = NSRect(origin: .zero, size: screenFrame.size)
            window?.contentView = host
            overlayView = host
            window?.orderFrontRegardless()
        } else {
            // Bug2: スクリーンが変わった場合は overlayView を破棄して再構築する
            if window?.frame != screenFrame {
                window?.setFrame(screenFrame, display: false)
                overlayView?.frame = NSRect(origin: .zero, size: screenFrame.size)
                // スクリーン対応：contentView を再生成して正しいスクリーンに絚び付ける
                let host = OverlayHostingView(rootView: makeOverlayView())
                host.frame = NSRect(origin: .zero, size: screenFrame.size)
                window?.contentView = host
                overlayView = host
            } else {
                // レイアウト・ホバー状態だけ差し替え（NSHostingView は使い回す）
                overlayView?.rootView = makeOverlayView()
            }
        }
        // hide() の completion で orderOut 済みでも、再表示時に必ず前面化
        window?.orderFrontRegardless()
    }

    private func targetScreen() -> NSScreen? {
        let mouse = NSEvent.mouseLocation
        return NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main
    }

    private func makeOverlayView() -> OverlayView {
        OverlayView(
            layout: currentLayout ?? LayoutStore.shared.activeLayout ?? LayoutTemplates.half,
            hoveredZoneID: hoveredZoneID
        )
    }

    private func animateIn() {
        let speed = AppConfig.shared.animationSpeed
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = speed.fadeIn
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window?.animator().alphaValue = 1
        }
    }

    private func animateOut() {
        let speed = AppConfig.shared.animationSpeed
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = speed.fadeOut
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            window?.animator().alphaValue = 0
        } completionHandler: { [weak self] in
            // 途中で再表示された場合は隠さない
            guard let self, let win = self.window, win.alphaValue <= 0.001 else { return }
            self.window?.orderOut(nil)
            self.hoveredZoneID = nil
        }
    }
}

/// NSHostingView サブクラス（rootView を動的更新可能）
final class OverlayHostingView: NSHostingView<OverlayView> {}
