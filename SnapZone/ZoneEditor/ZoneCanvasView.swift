import SwiftUI

// MARK: - ZoneCanvasView

struct ZoneCanvasView: View {
    @Binding var layout: Layout
    @Binding var selectedZoneID: UUID?

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // Background
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { selectedZoneID = nil }

                // Render each zone
                ForEach($layout.zones) { $zone in
                    ZoneCellView(
                        zone: $zone,
                        isSelected: zone.id == selectedZoneID,
                        canvasSize: geo.size,
                        onSelect: { selectedZoneID = zone.id },
                        onDeselect: { selectedZoneID = nil },
                        onSplitH: { splitH(zone: zone, geo: geo) },
                        onSplitV: { splitV(zone: zone, geo: geo) },
                        onDelete: {
                            layout.zones.removeAll { $0.id == zone.id }
                            if selectedZoneID == zone.id { selectedZoneID = nil }
                        }
                    )
                }
            }
        }
    }

    private func splitH(zone: Zone, geo: GeometryProxy) {
        guard let idx = layout.zones.firstIndex(where: { $0.id == zone.id }) else { return }
        let r = zone.frame.cgRect
        var z1 = zone; z1.frame = CodableRect(CGRect(x: r.minX, y: r.minY, width: r.width / 2, height: r.height))
        let z2 = Zone(frame: CodableRect(CGRect(x: r.midX, y: r.minY, width: r.width / 2, height: r.height)), colorIndex: (zone.colorIndex + 1) % 8)
        layout.zones[idx] = z1
        layout.zones.insert(z2, at: idx + 1)
        selectedZoneID = z1.id
    }

    private func splitV(zone: Zone, geo: GeometryProxy) {
        guard let idx = layout.zones.firstIndex(where: { $0.id == zone.id }) else { return }
        let r = zone.frame.cgRect
        var z1 = zone; z1.frame = CodableRect(CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height / 2))
        let z2 = Zone(frame: CodableRect(CGRect(x: r.minX, y: r.midY, width: r.width, height: r.height / 2)), colorIndex: (zone.colorIndex + 1) % 8)
        layout.zones[idx] = z1
        layout.zones.insert(z2, at: idx + 1)
        selectedZoneID = z1.id
    }
}

// MARK: - ZoneCellView

struct ZoneCellView: View {
    @Binding var zone: Zone
    let isSelected: Bool
    let canvasSize: CGSize
    let onSelect: () -> Void
    let onDeselect: () -> Void
    let onSplitH: () -> Void
    let onSplitV: () -> Void
    let onDelete: () -> Void

    @State private var dragStartOrigin: CGPoint? = nil

    enum Edge { case trailing, bottom, bottomTrailing }

    private var frame: CGRect { zone.frame.cgRect }
    private var color: CodableColor { zone.color }

    private var pixelX: CGFloat { frame.minX * canvasSize.width }
    private var pixelY: CGFloat { frame.minY * canvasSize.height }
    private var pixelW: CGFloat { max(40, frame.width * canvasSize.width - 2) }
    private var pixelH: CGFloat { max(40, frame.height * canvasSize.height - 2) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Zone body — ドラッグで移動
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(red: color.red, green: color.green, blue: color.blue)
                    .opacity(isSelected ? 0.40 : 0.25))
                .overlay(
                    RoundedRectangle(cornerRadius: 6)
                        .stroke(
                            Color(red: color.red, green: color.green, blue: color.blue)
                                .opacity(isSelected ? 1.0 : 0.6),
                            lineWidth: isSelected ? 2 : 1
                        )
                )
                .gesture(
                    DragGesture(minimumDistance: 3)
                        .onChanged { v in
                            // ドラッグ開始時の座標を一度だけ記録する
                            // （毎フレーム frame が変わるため差分で計算しないと暴れる）
                            if dragStartOrigin == nil {
                                dragStartOrigin = CGPoint(x: frame.minX, y: frame.minY)
                                if !isSelected { onSelect() }
                            }
                            guard let start = dragStartOrigin else { return }
                            let newX = max(0, min(1.0 - frame.width,
                                start.x + Double(v.translation.width)  / Double(canvasSize.width)))
                            let newY = max(0, min(1.0 - frame.height,
                                start.y + Double(v.translation.height) / Double(canvasSize.height)))
                            zone.frame = CodableRect(x: newX, y: newY,
                                                     width: frame.width, height: frame.height)
                        }
                        .onEnded { _ in dragStartOrigin = nil }
                )
                .cursor(.openHand)

            // Size label
            Text(String(format: "%.0f%% × %.0f%%", frame.width * 100, frame.height * 100))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.9))
                .shadow(color: .black.opacity(0.4), radius: 1, x: 0, y: 1)
                .padding(.top, 6)
                .padding(.leading, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .allowsHitTesting(false)

            // Action buttons (selected only)
            if isSelected {
                VStack {
                    Spacer()
                    HStack(spacing: 4) {
                        Spacer()
                        actionButton("⇔") { onSplitH() }
                        actionButton("⇕") { onSplitV() }
                        actionButton("✕", color: .red.opacity(0.8)) { onDelete() }
                    }
                    .padding(.bottom, 6)
                    .padding(.trailing, 6)
                }
                .allowsHitTesting(true)
            }

            // Right edge drag handle
            HStack {
                Spacer()
                Color.white.opacity(isSelected ? 0.4 : 0)
                    .frame(width: 6)
                    .gesture(
                        DragGesture()
                            .onChanged { v in
                                let newW = max(0.05, Double(pixelW + v.translation.width) / Double(canvasSize.width))
                                zone.frame = CodableRect(x: frame.minX, y: frame.minY,
                                    width: min(newW, 1.0 - frame.minX), height: frame.height)
                            }
                    )
                    .cursor(.resizeLeftRight)
            }

            // Bottom edge drag handle
            VStack {
                Spacer()
                Color.white.opacity(isSelected ? 0.4 : 0)
                    .frame(height: 6)
                    .gesture(
                        DragGesture()
                            .onChanged { v in
                                let newH = max(0.05, Double(pixelH + v.translation.height) / Double(canvasSize.height))
                                zone.frame = CodableRect(x: frame.minX, y: frame.minY,
                                    width: frame.width, height: min(newH, 1.0 - frame.minY))
                            }
                    )
                    .cursor(.resizeUpDown)
            }
        }
        .frame(width: pixelW, height: pixelH)
        .offset(x: pixelX + 1, y: pixelY + 1)
        .contentShape(Rectangle())
        .onTapGesture { isSelected ? onDeselect() : onSelect() }
    }

    @ViewBuilder
    private func actionButton(_ label: String, color: Color = .white.opacity(0.25), action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(color)
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Cursor helper

extension View {
    func cursor(_ cursor: NSCursor) -> some View {
        self.onHover { inside in
            if inside { cursor.push() } else { NSCursor.pop() }
        }
    }
}
