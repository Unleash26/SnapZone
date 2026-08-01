import AppKit
import CoreGraphics

/// AXUIElement を使ってウィンドウの位置・サイズを操作する
final class WindowMover {
    static let shared = WindowMover()
    private init() {}

    /// 指定座標にある最前面ウィンドウの AXUIElement を返す
    func windowElement(at point: CGPoint) -> AXUIElement? {
        // AXUIElementCopyElementAtPosition は左上原点（CGEvent 座標と同じ）
        let systemWide = AXUIElementCreateSystemWide()
        var element: AXUIElement?
        let result = AXUIElementCopyElementAtPosition(systemWide, Float(point.x), Float(point.y), &element)
        guard result == .success, let el = element else { return nil }

        // ウィンドウレベルまで遡る（深さ上限付き）
        return windowAncestor(of: el, depth: 0)
    }

    /// ウィンドウの現在位置（AX座標: 左上原点）を返す
    func windowPosition(of window: AXUIElement) -> CGPoint? {
        var value: CFTypeRef?
        let result = AXUIElementCopyAttributeValue(window, kAXPositionAttribute as CFString, &value)
        guard result == .success, let raw = value else { return nil }
        guard CFGetTypeID(raw) == AXValueGetTypeID() else { return nil }

        let axValue = raw as! AXValue
        guard AXValueGetType(axValue) == .cgPoint else { return nil }

        var point = CGPoint.zero
        guard AXValueGetValue(axValue, .cgPoint, &point) else { return nil }
        return point
    }

    /// AX要素からウィンドウ祖先を再帰で探す（無限ループ防止のため最大深さ 20）
    private func windowAncestor(of element: AXUIElement, depth: Int) -> AXUIElement? {
        guard depth < 20 else { return nil }  // 安全弁

        var role: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
        if let r = role as? String, r == kAXWindowRole as String {
            return element
        }
        var parent: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXParentAttribute as CFString, &parent)
        guard let p = parent,
              CFGetTypeID(p) == AXUIElementGetTypeID() else { return nil }
        return windowAncestor(of: p as! AXUIElement, depth: depth + 1)
    }

    /// ゾーンの相対座標をスクリーン絶対座標に変換してウィンドウを移動・リサイズ
    func move(window: AXUIElement, to zone: Zone) {
        // CGEvent の座標（左上原点）からゾーンが属するスクリーンを特定
        guard let screen = screenContaining(zone: zone) else { return }
        let padding = CGFloat(AppConfig.shared.zonePadding)
        let r = zone.frame.cgRect

        // NSScreen.visibleFrame: Dock/Menu バーを除いた領域（AppKit 左下原点）
        let screenFrame = screen.visibleFrame
        let primaryH = NSScreen.screens.first?.frame.height ?? screen.frame.height

        // 相対座標 → AppKit 絶対座標
        let absX = screenFrame.minX + r.minX * screenFrame.width  + padding
        let absW = r.width  * screenFrame.width  - padding * 2
        let absH = r.height * screenFrame.height - padding * 2
        // AppKit Y（左下原点）→ 上端 Y
        let absY = screenFrame.minY + (1.0 - r.minY - r.height) * screenFrame.height + padding

        // AX 座標は左上原点に変換
        let axY = primaryH - absY - absH

        var newOrigin = CGPoint(x: absX, y: axY)
        var newSize   = CGSize(width: max(1, absW), height: max(1, absH))

        let originVal = AXValueCreate(.cgPoint, &newOrigin)!
        let sizeVal   = AXValueCreate(.cgSize,  &newSize)!

        AXUIElementSetAttributeValue(window, kAXPositionAttribute as CFString, originVal)
        AXUIElementSetAttributeValue(window, kAXSizeAttribute as CFString, sizeVal)
    }

    // MARK: - Multi-monitor support

    /// ゾーンの中心点が属するスクリーンを返す（マルチモニター対応）
    private func screenContaining(zone: Zone) -> NSScreen? {
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        // ゾーン中心の相対座標（0〜1）をプライマリスクリーン基準の絶対座標に変換して判定
        // ただしゾーン座標はスクリーン相対なので、まず全スクリーンを相対座標に対応させる
        // 最もシンプルな実装：アクティブスクリーン（キーウィンドウがある画面）を使う
        return NSScreen.screens.first { screen in
            // screen.frame は AppKit 左下原点
            // CGEvent Y への変換: screenTop = primaryH - screen.frame.maxY
            let screenTopInCG = primaryH - screen.frame.maxY
            let cgScreenRect = CGRect(
                x: screen.frame.minX,
                y: screenTopInCG,
                width: screen.frame.width,
                height: screen.frame.height
            )
            // ゾーン中心をプライマリスクリーンの CGEvent 座標系で表す（ただし相対座標のため対応不能）
            // → 実用的にはマウスカーソルがいるスクリーンを返す
            let mouseLocation = NSEvent.mouseLocation
            let axMouseY = primaryH - mouseLocation.y
            return cgScreenRect.contains(CGPoint(x: mouseLocation.x, y: axMouseY))
        } ?? NSScreen.main
    }
}
