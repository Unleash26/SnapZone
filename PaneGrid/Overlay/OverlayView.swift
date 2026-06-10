import SwiftUI

// MARK: - OverlayView (root)

struct OverlayView: View {
    let layout: Layout
    let hoveredZoneID: UUID?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                Color.clear

                ForEach(Array(layout.zones.enumerated()), id: \.element.id) { index, zone in
                    OverlayZoneView(
                        zone: zone,
                        zoneIndex: index,
                        isHovered: zone.id == hoveredZoneID,
                        canvasSize: geo.size,
                        padding: CGFloat(AppConfig.shared.zonePadding)
                    )
                }
            }
        }
        .ignoresSafeArea()
    }
}

// MARK: - OverlayZoneView

struct OverlayZoneView: View {
    let zone: Zone
    let zoneIndex: Int
    let isHovered: Bool
    let canvasSize: CGSize
    let padding: CGFloat

    private var color: CodableColor { zone.color }
    private var frame: CGRect {
        let r = zone.frame.cgRect
        return CGRect(
            x: r.minX * canvasSize.width  + padding,
            y: r.minY * canvasSize.height + padding,
            width:  r.width  * canvasSize.width  - padding * 2,
            height: r.height * canvasSize.height - padding * 2
        )
    }

    var body: some View {
        let c = Color(red: color.red, green: color.green, blue: color.blue)

        ZStack {
            // Base fill
            RoundedRectangle(cornerRadius: 10)
                .fill(c.opacity(isHovered ? 0.30 : 0.12))

            // Border
            RoundedRectangle(cornerRadius: 10)
                .stroke(c.opacity(isHovered ? 0.95 : 0.55), lineWidth: isHovered ? 2.5 : 1.5)

            // Glow when hovered
            if isHovered {
                RoundedRectangle(cornerRadius: 10)
                    .fill(c.opacity(0.15))
                    .blur(radius: 12)
                    .scaleEffect(1.05)
            }

            // Zone number label
            if AppConfig.shared.showZoneNumbers {
                Text("\(zoneIndex + 1)")
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .foregroundColor(c.opacity(isHovered ? 0.9 : 0.5))
            }
        }
        .frame(width: frame.width, height: frame.height)
        .offset(x: frame.minX, y: frame.minY)
        .animation(.easeInOut(duration: 0.1), value: isHovered)
    }
}
