import AppKit

/// アクティブなレイアウトのゾーンヒットテストを管理する
final class SnapEngine {
    static let shared = SnapEngine()
    private init() {}

    private var currentLayout: Layout?
    @MainActor private(set) var hoveredZoneID: UUID?

    func updateLayout(_ layout: Layout) {
        currentLayout = layout
    }

    /// カーソル座標（スクリーン左上原点）からヒットしたゾーンを返す
    /// Bug3: LayoutStore (メインスレッド専用) へのアクセスを保護するため @MainActor でマーク
    @MainActor func hitZone(at screenPoint: CGPoint) -> Zone? {
        guard let layout = currentLayout ?? LayoutStore.shared.activeLayout else {
            print("[PaneGrid] hitZone: no layout available")
            return nil
        }
        guard let screen = screenForCGPoint(screenPoint) else {
            print("[PaneGrid] hitZone: no screen for point \(screenPoint)")
            return nil
        }
        let rel = relativePoint(screenPoint, in: screen)
        let hit = layout.zones.first { $0.frame.cgRect.contains(rel) }
        return hit
    }

    /// ホバー中のゾーンIDを更新してオーバーレイに通知
    @MainActor func updateHover(at screenPoint: CGPoint, force: Bool = false) {
        let zone = hitZone(at: screenPoint)
        let newID = zone?.id
        if force || newID != hoveredZoneID {
            hoveredZoneID = newID
            OverlayWindowController.shared.highlightZone(id: newID)
        }
    }

    /// CGEvent 座標（左上原点）のポイントが属するスクリーンを返す
    @MainActor private func screenForCGPoint(_ point: CGPoint) -> NSScreen? {
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        for screen in NSScreen.screens {
            let f = screen.frame
            // NSScreen.frame (AppKit 左下原点) → CGEvent 座標 (左上原点) に変換
            let screenTopInCG = primaryH - f.maxY
            let cgRect = CGRect(x: f.minX, y: screenTopInCG, width: f.width, height: f.height)
            if cgRect.contains(point) {
                return screen
            }
        }
        return NSScreen.main
    }

    /// スクリーン絶対座標（CGEvent: 左上原点）→ 相対座標（0～1）に変換
    ///
    /// - CGEvent の座標はプライマリスクリーン左上を原点とする
    /// - NSScreen.frame は AppKit 座標（プライマリスクリーン左下を原点）
    /// - そのため Y 方向は「プライマリスクリーンの高さ - AppKit の maxY」が
    ///   CGEvent 上でのそのスクリーンの上端になる
    @MainActor private func relativePoint(_ point: CGPoint, in screen: NSScreen) -> CGPoint {
        // プライマリスクリーン（AppKit 座標の Y=0 基準）の高さ
        let primaryH = NSScreen.screens.first?.frame.height ?? screen.frame.height
        // WindowMover / OverlayWindowController と同じ作業領域を基準にする。
        let f = screen.visibleFrame

        // スクリーン左端・上端（CGEvent 左上原点）での位置
        let screenLeft = f.minX
        let screenTop  = primaryH - f.maxY  // AppKit 左下原点 → CGEvent 左上原点変換

        let relX = (point.x - screenLeft) / f.width
        let relY = (point.y - screenTop)  / f.height
        return CGPoint(x: max(0, min(1, relX)), y: max(0, min(1, relY)))
    }
}
