import Foundation
import AppKit

// MARK: - CodableColor

struct CodableColor: Codable, Equatable {
    var red: Double
    var green: Double
    var blue: Double
    var alpha: Double

    var nsColor: NSColor {
        NSColor(red: red, green: green, blue: blue, alpha: alpha)
    }

    static let zoneColors: [CodableColor] = [
        CodableColor(red: 0.29, green: 0.56, blue: 0.85, alpha: 0.35), // Blue
        CodableColor(red: 0.56, green: 0.35, blue: 0.85, alpha: 0.35), // Purple
        CodableColor(red: 0.25, green: 0.72, blue: 0.52, alpha: 0.35), // Green
        CodableColor(red: 0.95, green: 0.60, blue: 0.25, alpha: 0.35), // Orange
        CodableColor(red: 0.85, green: 0.35, blue: 0.45, alpha: 0.35), // Red
        CodableColor(red: 0.25, green: 0.72, blue: 0.80, alpha: 0.35), // Teal
        CodableColor(red: 0.85, green: 0.75, blue: 0.20, alpha: 0.35), // Yellow
        CodableColor(red: 0.65, green: 0.45, blue: 0.85, alpha: 0.35), // Lavender
    ]
}

// MARK: - CodableRect

struct CodableRect: Codable, Equatable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }

    init(_ rect: CGRect) {
        x = rect.origin.x
        y = rect.origin.y
        width = rect.size.width
        height = rect.size.height
    }

    init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x; self.y = y; self.width = width; self.height = height
    }
}

// MARK: - Zone

struct Zone: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    /// 0.0〜1.0 の相対座標（モニター全体に対する割合、左上が原点）
    var frame: CodableRect
    var colorIndex: Int = 0

    var color: CodableColor {
        CodableColor.zoneColors[colorIndex % CodableColor.zoneColors.count]
    }
}

// MARK: - Layout

struct Layout: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var zones: [Zone]
    var spacing: Int = 4
    var isTemplate: Bool = false
}

extension Layout {
    /// True when `candidate` overlaps any zone except `excluding`.
    /// Edge-to-edge contact is allowed; only area overlap is blocked.
    func overlapsAnyZone(_ candidate: CGRect, excluding: UUID, epsilon: CGFloat = 0.0005) -> Bool {
        let c = candidate.standardized
        guard c.width > 0, c.height > 0 else { return true }
        let cInner = c.insetBy(dx: epsilon, dy: epsilon)

        for zone in zones where zone.id != excluding {
            let other = zone.frame.cgRect.standardized.insetBy(dx: epsilon, dy: epsilon)
            if cInner.intersects(other) { return true }
        }
        return false
    }
}
