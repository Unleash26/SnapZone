import SwiftUI

// MARK: - ZoneSharedEdge (top-level, used by ZoneCanvasView + EdgeDividerHandle)

struct ZoneSharedEdge: Identifiable {
    let id: String
    enum Axis { case vertical, horizontal }
    let axis: Axis
    let position: Double
    let spanMin:  Double
    let spanMax:  Double
}

// MARK: - ZoneCanvasView

struct ZoneCanvasView: View {
    @Binding var layout: Layout
    @Binding var selectedZoneID: UUID?
    var onCommit: (() -> Void)? = nil

    @State private var sliceStart: CGPoint? = nil
    @State private var sliceEnd:   CGPoint? = nil
    @State private var sliceIsVertical = true

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                // 1. Background — slice + deselect
                Color.clear
                    .contentShape(Rectangle())
                    .gesture(sliceGesture(geo: geo))
                    .onTapGesture { selectedZoneID = nil }
                    .zIndex(0)

                // 2. Zone bodies — no edge handles
                ForEach($layout.zones) { $zone in
                    let zoneID = zone.id
                    ZoneCellView(
                        zone: $zone,
                        allZones: $layout.zones,
                        isSelected: zoneID == selectedZoneID,
                        canvasSize: geo.size,
                        onSelect:   { selectedZoneID = zoneID },
                        onDeselect: { selectedZoneID = nil },
                        onSplitH:   { splitH(zone: zone) },
                        onSplitV:   { splitV(zone: zone) },
                        onDelete:   { deleteZone(zone) },
                        onCommit:   onCommit
                    )
                    // Keep stable layering; only selected zone rises above siblings.
                    .zIndex(zoneID == selectedZoneID ? 5 : 1)
                }

                // 3. Edge divider handles
                let edges: [ZoneSharedEdge] = computeEdges(geo: geo)
                ForEach(edges) { edge in
                    EdgeDividerHandle(
                        edge: edge,
                        layout: $layout,
                        canvasSize: geo.size,
                        onCommit: onCommit
                    )
                    .zIndex(20) // always on top
                }

                // 4. Slice preview
                if let s = sliceStart, let e = sliceEnd {
                    slicePreview(start: s, end: e, geo: geo).zIndex(30)
                }
            }
        }
    }

    // MARK: - Shared Edge Detection

    private func computeEdges(geo: GeometryProxy) -> [ZoneSharedEdge] {
        var result: [ZoneSharedEdge] = []
        let zones = layout.zones
        let tol = 0.025
        var usedV = Set<Int>()
        var usedH = Set<Int>()

        for i in zones.indices {
            for j in zones.indices where j > i {
                let a = zones[i].frame.cgRect
                let b = zones[j].frame.cgRect

                // Vertical shared edge
                let isRightLeft = abs(a.maxX - b.minX) < tol
                let isLeftRight = abs(b.maxX - a.minX) < tol
                
                if isRightLeft || isLeftRight {
                    let edgePos = isRightLeft ? a.maxX : b.maxX
                    let vKey = Int((edgePos * 1000).rounded())
                    if !usedV.contains(vKey) {
                        let yMin = max(a.minY, b.minY)
                        let yMax = min(a.maxY, b.maxY)
                        if yMax > yMin + tol {
                            usedV.insert(vKey)
                            let leftIDs = zones
                                .filter { abs($0.frame.cgRect.maxX - edgePos) < tol }
                                .map(\.id.uuidString)
                                .sorted()
                                .joined(separator: ",")
                            let rightIDs = zones
                                .filter { abs($0.frame.cgRect.minX - edgePos) < tol }
                                .map(\.id.uuidString)
                                .sorted()
                                .joined(separator: ",")
                            let edgeID = "v-\(leftIDs)|\(rightIDs)"
                            result.append(ZoneSharedEdge(id: edgeID, axis: .vertical, position: edgePos, spanMin: yMin, spanMax: yMax))
                        }
                    }
                }

                // Horizontal shared edge
                let isBottomTop = abs(a.maxY - b.minY) < tol
                let isTopBottom = abs(b.maxY - a.minY) < tol

                if isBottomTop || isTopBottom {
                    let edgePos = isBottomTop ? a.maxY : b.maxY
                    let hKey = Int((edgePos * 1000).rounded())
                    if !usedH.contains(hKey) {
                        let xMin = max(a.minX, b.minX)
                        let xMax = min(a.maxX, b.maxX)
                        if xMax > xMin + tol {
                            usedH.insert(hKey)
                            let topIDs = zones
                                .filter { abs($0.frame.cgRect.maxY - edgePos) < tol }
                                .map(\.id.uuidString)
                                .sorted()
                                .joined(separator: ",")
                            let bottomIDs = zones
                                .filter { abs($0.frame.cgRect.minY - edgePos) < tol }
                                .map(\.id.uuidString)
                                .sorted()
                                .joined(separator: ",")
                            let edgeID = "h-\(topIDs)|\(bottomIDs)"
                            result.append(ZoneSharedEdge(id: edgeID, axis: .horizontal, position: edgePos, spanMin: xMin, spanMax: xMax))
                        }
                    }
                }
            }
        }
        return result
    }

    // MARK: - Slice Preview

    @ViewBuilder
    private func slicePreview(start: CGPoint, end: CGPoint, geo: GeometryProxy) -> some View {
        let midX = (start.x + end.x) / 2
        let midY = (start.y + end.y) / 2
        Canvas { ctx, size in
            var path = Path()
            if sliceIsVertical {
                path.move(to: CGPoint(x: midX, y: 0))
                path.addLine(to: CGPoint(x: midX, y: size.height))
            } else {
                path.move(to: CGPoint(x: 0, y: midY))
                path.addLine(to: CGPoint(x: size.width, y: midY))
            }
            ctx.stroke(path, with: .color(.white.opacity(0.85)),
                       style: StrokeStyle(lineWidth: 2, dash: [8, 5]))
        }
        .allowsHitTesting(false)
    }

    // MARK: - Slice Gesture

    private func sliceGesture(geo: GeometryProxy) -> some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { v in
                if sliceStart == nil { sliceStart = v.startLocation }
                sliceEnd = v.location
                sliceIsVertical = abs(v.translation.width) >= abs(v.translation.height)
            }
            .onEnded { v in
                if let s = sliceStart { performSlice(start: s, end: v.location, geo: geo) }
                sliceStart = nil; sliceEnd = nil
                onCommit?()
            }
    }

    private func performSlice(start: CGPoint, end: CGPoint, geo: GeometryProxy) {
        let normX = snap(((start.x + end.x) / 2) / geo.size.width)
        let normY = snap(((start.y + end.y) / 2) / geo.size.height)
        let min4  = 0.04
        var newZones: [Zone] = []
        var hit = false

        for zone in layout.zones {
            let r = zone.frame.cgRect
            if sliceIsVertical, normX > r.minX + min4, normX < r.maxX - min4 {
                var z1 = zone
                z1.frame = CodableRect(x: r.minX, y: r.minY, width: normX - r.minX, height: r.height)
                let z2 = Zone(frame: CodableRect(x: normX, y: r.minY, width: r.maxX - normX, height: r.height),
                              colorIndex: (zone.colorIndex + 1) % 8)
                newZones += [z1, z2]; hit = true
            } else if !sliceIsVertical, normY > r.minY + min4, normY < r.maxY - min4 {
                var z1 = zone
                z1.frame = CodableRect(x: r.minX, y: r.minY, width: r.width, height: normY - r.minY)
                let z2 = Zone(frame: CodableRect(x: r.minX, y: normY, width: r.width, height: r.maxY - normY),
                              colorIndex: (zone.colorIndex + 1) % 8)
                newZones += [z1, z2]; hit = true
            } else {
                newZones.append(zone)
            }
        }
        if hit { layout.zones = newZones; selectedZoneID = nil }
    }

    // MARK: - Split / Delete

    private func splitH(zone: Zone) {
        guard let idx = layout.zones.firstIndex(where: { $0.id == zone.id }) else { return }
        let r = zone.frame.cgRect
        var z1 = zone
        z1.frame = CodableRect(x: r.minX, y: r.minY, width: r.width / 2, height: r.height)
        let z2 = Zone(frame: CodableRect(x: r.midX, y: r.minY, width: r.width / 2, height: r.height),
                      colorIndex: (zone.colorIndex + 1) % 8)
        layout.zones[idx] = z1; layout.zones.insert(z2, at: idx + 1)
        selectedZoneID = z1.id; onCommit?()
    }

    private func splitV(zone: Zone) {
        guard let idx = layout.zones.firstIndex(where: { $0.id == zone.id }) else { return }
        let r = zone.frame.cgRect
        var z1 = zone
        z1.frame = CodableRect(x: r.minX, y: r.minY, width: r.width, height: r.height / 2)
        let z2 = Zone(frame: CodableRect(x: r.minX, y: r.midY, width: r.width, height: r.height / 2),
                      colorIndex: (zone.colorIndex + 1) % 8)
        layout.zones[idx] = z1; layout.zones.insert(z2, at: idx + 1)
        selectedZoneID = z1.id; onCommit?()
    }

    private func deleteZone(_ zone: Zone) {
        guard layout.zones.count > 1 else { return }
        let r = zone.frame.cgRect; let eps = 0.018
        var bestIdx: Int? = nil; var bestArea: Double = -1
        for (i, other) in layout.zones.enumerated() {
            guard other.id != zone.id else { continue }
            let o = other.frame.cgRect; let area = o.width * o.height
            let adj = (abs(o.minX - r.maxX) < eps && o.minY < r.maxY && o.maxY > r.minY) ||
                      (abs(o.maxX - r.minX) < eps && o.minY < r.maxY && o.maxY > r.minY) ||
                      (abs(o.minY - r.maxY) < eps && o.minX < r.maxX && o.maxX > r.minX) ||
                      (abs(o.maxY - r.minY) < eps && o.minX < r.maxX && o.maxX > r.minX)
            if adj && area > bestArea { bestArea = area; bestIdx = i }
        }
        // Bug5: union 後に他ゾーンと重複しないか検証してから適用する
        if let idx = bestIdx {
            let merged = layout.zones[idx].frame.cgRect.union(r)
            var tempZones = layout.zones
            tempZones[idx].frame = CodableRect(merged)
            tempZones.removeAll { $0.id == zone.id }
            let hasOverlap = tempZones.enumerated().contains { (i, a) in
                tempZones.enumerated().contains { (j, b) in
                    guard i < j else { return false }
                    let ai = a.frame.cgRect.insetBy(dx: 0.001, dy: 0.001)
                    let bi = b.frame.cgRect.insetBy(dx: 0.001, dy: 0.001)
                    return ai.intersects(bi)
                }
            }
            if !hasOverlap {
                layout.zones = tempZones
            } else {
                // 重複する場合は単純に削除（空白が生じるが崩壊よりはマシ）
                layout.zones.removeAll { $0.id == zone.id }
            }
        } else {
            layout.zones.removeAll { $0.id == zone.id }
        }
        if selectedZoneID == zone.id { selectedZoneID = nil }
        onCommit?()
    }

    private func snap(_ v: Double) -> Double { (v / 0.05).rounded() * 0.05 }
}

// MARK: - EdgeDividerHandle
// Rendered ABOVE all zones — no z-order interference

struct EdgeDividerHandle: View {

    let edge: ZoneSharedEdge
    @Binding var layout: Layout
    let canvasSize: CGSize
    var onCommit: (() -> Void)?

    @State private var dragStart: Double? = nil
    @State private var leadingZoneIDs: Set<UUID> = []
    @State private var trailingZoneIDs: Set<UUID> = []
    @State private var isHovered = false

    private let tol    = 0.025 // relaxed tolerance for edge detection
    private let snap   = 0.01 // 1% granularity
    private let minSz  = 0.04 // allow smaller zones during drag
    private let hitW: CGFloat = 24   // wider hit area for easier grab

    var body: some View {
        switch edge.axis {
        case .vertical:
            let px  = edge.position * canvasSize.width
            let sy  = edge.spanMin  * canvasSize.height
            let sh  = (edge.spanMax - edge.spanMin) * canvasSize.height
            ZStack {
                // Hit area
                Color.clear
                    .frame(width: hitW, height: sh)
                    .contentShape(Rectangle())
                // Visual bar
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white.opacity(isHovered || dragStart != nil ? 0.90 : 0.25))
                    .frame(width: isHovered || dragStart != nil ? 5 : 3, height: sh)
                    .shadow(color: .accentColor.opacity(isHovered ? 1.0 : 0), radius: 5)
                    .animation(.easeInOut(duration: 0.12), value: isHovered)
            }
            .offset(x: px - hitW / 2, y: sy)
            .gesture(vDrag)
            .cursor(.resizeLeftRight)
            .onHover { isHovered = $0 }

        case .horizontal:
            let py  = edge.position * canvasSize.height
            let sx  = edge.spanMin  * canvasSize.width
            let sw  = (edge.spanMax - edge.spanMin) * canvasSize.width
            ZStack {
                Color.clear
                    .frame(width: sw, height: hitW)
                    .contentShape(Rectangle())
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.white.opacity(isHovered || dragStart != nil ? 0.85 : 0.22))
                    .frame(width: sw, height: isHovered || dragStart != nil ? 4 : 2)
                    .shadow(color: .accentColor.opacity(isHovered ? 0.9 : 0), radius: 4)
                    .animation(.easeInOut(duration: 0.12), value: isHovered)
            }
            .offset(x: sx, y: py - hitW / 2)
            .gesture(hDrag)
            .cursor(.resizeUpDown)
            .onHover { isHovered = $0 }
        }
    }

    // MARK: Vertical drag

    private var vDrag: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { v in
                if dragStart == nil {
                    dragStart = edge.position
                    let start = edge.position
                    leadingZoneIDs = Set(layout.zones.filter { abs($0.frame.cgRect.maxX - start) < tol }.map(\.id))
                    trailingZoneIDs = Set(layout.zones.filter { abs($0.frame.cgRect.minX - start) < tol }.map(\.id))
                }
                guard let start = dragStart else { return }
                let delta = Double(v.translation.width) / Double(canvasSize.width)
                var newX = start + delta
                let leftLimit = layout.zones
                    .filter { leadingZoneIDs.contains($0.id) }
                    .map { $0.frame.cgRect.minX + minSz }
                    .max() ?? 0
                let rightLimit = layout.zones
                    .filter { trailingZoneIDs.contains($0.id) }
                    .map { $0.frame.cgRect.maxX - minSz }
                    .min() ?? 1
                newX = min(rightLimit, max(leftLimit, newX))
                
                let isShift = NSEvent.modifierFlags.contains(.shift)
                let fineSnap = isShift ? 0.005 : snap
                newX = (newX / fineSnap).rounded() * fineSnap
                
                for i in layout.zones.indices {
                    let f = layout.zones[i].frame.cgRect
                    let id = layout.zones[i].id
                    if leadingZoneIDs.contains(id) {
                        layout.zones[i].frame = CodableRect(x: f.minX, y: f.minY, width: newX - f.minX, height: f.height)
                    } else if trailingZoneIDs.contains(id) {
                        layout.zones[i].frame = CodableRect(x: newX, y: f.minY, width: f.maxX - newX, height: f.height)
                    }
                }
            }
            .onEnded { _ in
                dragStart = nil
                leadingZoneIDs = []
                trailingZoneIDs = []
                onCommit?()
            }
    }

    // MARK: Horizontal drag

    private var hDrag: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .global)
            .onChanged { v in
                if dragStart == nil {
                    dragStart = edge.position
                    let start = edge.position
                    leadingZoneIDs = Set(layout.zones.filter { abs($0.frame.cgRect.maxY - start) < tol }.map(\.id))
                    trailingZoneIDs = Set(layout.zones.filter { abs($0.frame.cgRect.minY - start) < tol }.map(\.id))
                }
                guard let start = dragStart else { return }
                let delta = Double(v.translation.height) / Double(canvasSize.height)
                var newY = start + delta
                let topLimit = layout.zones
                    .filter { leadingZoneIDs.contains($0.id) }
                    .map { $0.frame.cgRect.minY + minSz }
                    .max() ?? 0
                let btmLimit = layout.zones
                    .filter { trailingZoneIDs.contains($0.id) }
                    .map { $0.frame.cgRect.maxY - minSz }
                    .min() ?? 1
                newY = min(btmLimit, max(topLimit, newY))
                
                let isShift = NSEvent.modifierFlags.contains(.shift)
                let fineSnap = isShift ? 0.005 : snap
                newY = (newY / fineSnap).rounded() * fineSnap
                
                for i in layout.zones.indices {
                    let f = layout.zones[i].frame.cgRect
                    let id = layout.zones[i].id
                    if leadingZoneIDs.contains(id) {
                        layout.zones[i].frame = CodableRect(x: f.minX, y: f.minY, width: f.width, height: newY - f.minY)
                    } else if trailingZoneIDs.contains(id) {
                        layout.zones[i].frame = CodableRect(x: f.minX, y: newY, width: f.width, height: f.maxY - newY)
                    }
                }
            }
            .onEnded { _ in
                dragStart = nil
                leadingZoneIDs = []
                trailingZoneIDs = []
                onCommit?()
            }
    }
}

// MARK: - ZoneCellView  (no edge handles — handled by EdgeDividerHandle above)

struct ZoneCellView: View {
    @Binding var zone: Zone
    @Binding var allZones: [Zone]
    let isSelected:  Bool
    let canvasSize:  CGSize
    let onSelect:    () -> Void
    let onDeselect:  () -> Void
    let onSplitH:    () -> Void
    let onSplitV:    () -> Void
    let onDelete:    () -> Void
    var onCommit:    (() -> Void)?

    @State private var bodyOrigin: CGPoint? = nil
    @State private var isHovered  = false

    private var f:  CGRect        { zone.frame.cgRect }
    private var col: CodableColor { zone.color }
    private var tint: Color       { Color(red: col.red, green: col.green, blue: col.blue) }
    private var px: CGFloat { f.minX * canvasSize.width }
    private var py: CGFloat { f.minY * canvasSize.height }
    private var pw: CGFloat { f.width  * canvasSize.width }
    private var ph: CGFloat { f.height * canvasSize.height }
    private var cx: CGFloat { px + pw / 2 }
    private var cy: CGFloat { py + ph / 2 }
    private var canShowLabel: Bool { pw >= 72 && ph >= 44 }
    private var canShowActionBar: Bool { isSelected && pw >= 120 && ph >= 72 }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Body fill
            RoundedRectangle(cornerRadius: 8)
                .fill(tint.opacity(isSelected ? 0.28 : (isHovered ? 0.18 : 0.12)))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(
                            tint.opacity(isSelected ? 1.0 : (isHovered ? 0.70 : 0.40)),
                            lineWidth: isSelected ? 2.5 : 1.5
                        )
                )
                .animation(.easeInOut(duration: 0.1), value: isSelected)
                .animation(.easeInOut(duration: 0.08), value: isHovered)
                .gesture(bodyDragGesture)
                .onTapGesture { isSelected ? onDeselect() : onSelect() }
                .onHover { h in isHovered = h }
                .cursor(.openHand)

            // Label
            if canShowLabel { labelBlock }

            // Action bar (selected only)
            if canShowActionBar { actionBar }
        }
        .frame(width: pw, height: ph)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .position(x: cx, y: cy)
    }

    // MARK: - Label

    private var zoneIndex: Int {
        (allZones.firstIndex(where: { $0.id == zone.id }) ?? 0) + 1
    }

    private var labelBlock: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Zone \(zoneIndex)")
                .font(.system(size: 12, weight: .bold))
                .foregroundColor(.white.opacity(0.9))
            Text(String(format: "%.0f × %.0f%%", f.width * 100, f.height * 100))
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundColor(.white.opacity(0.55))
        }
        .shadow(color: .black.opacity(0.55), radius: 2, x: 0, y: 1)
        .padding(.top, 10).padding(.leading, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    // MARK: - Action Bar

    private var actionBar: some View {
        VStack(spacing: 0) {
            Spacer()
            HStack(spacing: 5) {
                Spacer()
                iconBtn("rectangle.split.2x1", tip: "Split V") { onSplitH() }
                iconBtn("rectangle.split.1x2", tip: "Split H") { onSplitV() }
                Color.white.opacity(0.3).frame(width: 1, height: 16)
                iconBtn("trash", tip: "Delete", red: true) { onDelete() }
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .background(.ultraThinMaterial)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding(.bottom, 8).padding(.trailing, 8)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .bottomTrailing)))
        .animation(.spring(response: 0.2, dampingFraction: 0.75), value: isSelected)
    }

    @ViewBuilder
    private func iconBtn(_ icon: String, tip: String, red: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(red ? .red : .white)
                .frame(width: 26, height: 26)
                .background(red ? Color.red.opacity(0.18) : Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .buttonStyle(.plain).help(tip)
    }

    // MARK: - Body Drag (move zone)

    private var bodyDragGesture: some Gesture {
        DragGesture(minimumDistance: 4)
            .onChanged { v in
                if bodyOrigin == nil {
                    bodyOrigin = CGPoint(x: f.minX, y: f.minY)
                    if !isSelected { onSelect() }
                }
                guard let o = bodyOrigin else { return }
                
                let isShift = NSEvent.modifierFlags.contains(.shift)
                let fineSnap = isShift ? 0.005 : 0.01
                
                var nx = o.x + Double(v.translation.width)  / Double(canvasSize.width)
                var ny = o.y + Double(v.translation.height) / Double(canvasSize.height)
                nx = clamp((nx / fineSnap).rounded() * fineSnap, 0, 1 - f.width)
                ny = clamp((ny / fineSnap).rounded() * fineSnap, 0, 1 - f.height)

                let candidate = CGRect(x: nx, y: ny, width: f.width, height: f.height)
                if !overlapsOtherZones(candidate) {
                    zone.frame = CodableRect(candidate)
                }
            }
            .onEnded { _ in bodyOrigin = nil; onCommit?() }
    }

    private func overlapsOtherZones(_ candidate: CGRect) -> Bool {
        let epsilon: CGFloat = 0.0005
        let c = candidate.standardized.insetBy(dx: epsilon, dy: epsilon)
        for other in allZones where other.id != zone.id {
            let o = other.frame.cgRect.standardized.insetBy(dx: epsilon, dy: epsilon)
            if c.intersects(o) { return true }
        }
        return false
    }

    private func snap(_ v: Double)  -> Double { (v / 0.01).rounded() * 0.01 }
    private func clamp(_ v: Double, _ lo: Double, _ hi: Double) -> Double { max(lo, min(hi, v)) }
}

// MARK: - Cursor helper
// Minor3: push/pop スタックが複数ビューの同時ホバーで乱れる問題を修正。
// set()を2度呼ぶことでスタック汚染なしにカーソルを切り替える。

extension View {
    func cursor(_ cursor: NSCursor) -> some View {
        self.onHover { isHovering in
            if isHovering {
                cursor.set()
            } else {
                NSCursor.arrow.set()
            }
        }
    }
}

// (ZoneSharedEdge is defined at the top of this file)
