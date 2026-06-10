import SwiftUI
import AppKit

// MARK: - ZoneEditorView

struct ZoneEditorView: View {
    @EnvironmentObject var layoutStore: LayoutStore
    @EnvironmentObject var appConfig: AppConfig

    @State private var editingLayout: Layout = LayoutTemplates.half
    @State private var isNewLayout = false
    @State private var selectedZoneID: UUID? = nil

    // Undo/Redo
    @State private var history: [Layout] = []
    @State private var historyIndex: Int = -1

    private var canUndo: Bool { historyIndex > 0 }
    private var canRedo: Bool { historyIndex < history.count - 1 }

    @State private var keyboardMonitor: Any? = nil

    private var hasUnsavedChanges: Bool {
        if isNewLayout { return !editingLayout.zones.isEmpty }
        guard let stored = layoutStore.layouts.first(where: { $0.id == editingLayout.id }) else { return false }
        return stored != editingLayout
    }

    var body: some View {
        HSplitView {
            sidePanel
                .frame(minWidth: 190, idealWidth: 210, maxWidth: 250)

            VStack(spacing: 0) {
                toolBar
                    .frame(height: 44)
                Divider()
                canvasArea
                Divider()
                controlsBar
                    .frame(height: 52)
            }

            // Right inspector — always shown, empty state when nothing selected
            ZoneInspectorView(
                layout: $editingLayout,
                selectedZoneID: selectedZoneID,
                onSplitH: { splitH() },
                onSplitV: { splitV() },
                onDelete: { deleteSelected() },
                onCommit: { pushHistory() }
            )
            .frame(minWidth: 170, idealWidth: 185, maxWidth: 210)
        }
        .onAppear { syncFromStore(); startKeyboardMonitor() }
        .onDisappear { stopKeyboardMonitor() }
        .onChange(of: layoutStore.activeLayoutID) { _ in syncFromStore() }
    }

    // MARK: - Toolbar

    private var toolBar: some View {
        HStack(spacing: 8) {
            // Undo / Redo
            Group {
                Button(action: undo) {
                    Image(systemName: "arrow.uturn.backward")
                }
                .disabled(!canUndo)
                .keyboardShortcut("z", modifiers: .command)
                .help("Undo (⌘Z)")

                Button(action: redo) {
                    Image(systemName: "arrow.uturn.forward")
                }
                .disabled(!canRedo)
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .help("Redo (⌘⇧Z)")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)

            Divider().frame(height: 18)

            // Duplicate
            Button(action: duplicateSelected) {
                Image(systemName: "plus.square.on.square")
            }
            .buttonStyle(.bordered)
            .controlSize(.small)
            .disabled(selectedZoneID == nil)
            .keyboardShortcut("d", modifiers: .command)
            .help("Duplicate (⌘D)")

            Divider().frame(height: 18)

            // Hint label
            Text("Drag on the canvas to draw a split line")
                .font(.system(size: 11))
                .foregroundColor(.secondary)

            Spacer()

            // Snap toggle
            Label("Snap to 5%", systemImage: "grid")
                .font(.system(size: 11))
                .foregroundColor(.secondary)
        }
        .padding(.horizontal, 14)
        .background(.ultraThinMaterial)
    }

    // MARK: - Side Panel

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Layouts")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 16).padding(.top, 16).padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 2) {
                    // New layout
                    Button(action: newLayout) {
                        HStack {
                            Image(systemName: "plus.circle.fill").foregroundColor(.accentColor)
                            Text("New Layout").font(.system(size: 13))
                            Spacer()
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.accentColor.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 8).padding(.bottom, 4)

                    sectionHeader("Templates")
                    ForEach(LayoutTemplates.all) { t in
                        SidePanelRow(layout: t, isActive: false) { applyTemplate(t) }
                    }

                    let customs = layoutStore.layouts.filter { !$0.isTemplate }
                    if !customs.isEmpty {
                        sectionHeader("Custom")
                        ForEach(customs) { l in
                            SidePanelRow(
                                layout: l,
                                isActive: l.id == layoutStore.activeLayoutID,
                                onTap: {
                                    editingLayout = l
                                    isNewLayout = false
                                    seedHistory()
                                },
                                onDelete: {
                                    layoutStore.delete(l.id)
                                    if editingLayout.id == l.id { newLayout() }
                                }
                            )
                        }
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .background(.ultraThinMaterial)
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16).padding(.top, 8).padding(.bottom, 2)
    }

    // MARK: - Canvas

    private var canvasArea: some View {
        GeometryReader { geo in
            let inset = max(12, min(28, geo.size.width * 0.045))
            ZStack {
                Color(nsColor: .windowBackgroundColor)
                // Screen-frame
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.primary.opacity(0.04))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.08), lineWidth: 1))
                    .padding(inset)

                ZoneCanvasView(
                    layout: $editingLayout,
                    selectedZoneID: $selectedZoneID,
                    onCommit: { pushHistory() }
                )
                .padding(inset)
            }
        }
    }

    // MARK: - Controls Bar

    private var controlsBar: some View {
        HStack(spacing: 12) {
            TextField("Layout Name", text: $editingLayout.name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 180)

            if let id = selectedZoneID, let zone = editingLayout.zones.first(where: { $0.id == id }) {
                let r = zone.frame.cgRect
                Text(String(format: "X:%.0f%% Y:%.0f%%  W:%.0f%% H:%.0f%%",
                            r.minX * 100, r.minY * 100, r.width * 100, r.height * 100))
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(.secondary)
                    .transition(.opacity)
                    .animation(.easeInOut(duration: 0.15), value: selectedZoneID)
            }

            Spacer()

            if hasUnsavedChanges {
                HStack(spacing: 4) {
                    Circle().fill(Color.orange).frame(width: 7, height: 7)
                    Text("Unsaved").font(.system(size: 11)).foregroundColor(.secondary)
                }
                .transition(.opacity.combined(with: .scale))
            }

            Button("Test") { testOverlay() }
                .buttonStyle(.bordered)

            Button("Save & Apply") { saveAndActivate() }
                .buttonStyle(.borderedProminent)
                .disabled(!hasUnsavedChanges)
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .animation(.easeInOut(duration: 0.2), value: hasUnsavedChanges)
    }

    // MARK: - Undo / Redo

    private func seedHistory() {
        history = [editingLayout]
        historyIndex = 0
    }

    private func pushHistory() {
        // Truncate redo stack
        if historyIndex < history.count - 1 {
            history = Array(history.prefix(historyIndex + 1))
        }
        history.append(editingLayout)
        if history.count > 30 { history.removeFirst() }
        historyIndex = history.count - 1
    }

    private func undo() {
        guard canUndo else { return }
        historyIndex -= 1
        editingLayout = history[historyIndex]
    }

    private func redo() {
        guard canRedo else { return }
        historyIndex += 1
        editingLayout = history[historyIndex]
    }

    // MARK: - Keyboard Monitor (macOS 13+)

    private func startKeyboardMonitor() {
        keyboardMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [self] event in
            return handleKeyDown(event)
        }
    }

    private func stopKeyboardMonitor() {
        if let m = keyboardMonitor { NSEvent.removeMonitor(m); keyboardMonitor = nil }
    }

    @discardableResult
    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        // Never hijack key events while the user is editing text fields.
        if isTextInputActive() { return event }

        let shift = event.modifierFlags.contains(.shift)
        let step: Double = shift ? 0.05 : 0.01
        switch event.keyCode {
        case 123: moveSelected(dx: -step, dy: 0)      // ←
        case 124: moveSelected(dx:  step, dy: 0)      // →
        case 126: moveSelected(dx: 0,     dy: -step)  // ↑
        case 125: moveSelected(dx: 0,     dy:  step)  // ↓
        case 51, 117:                                  // Delete / Fwd-Delete
            deleteSelected()
        default: return event
        }
        return nil  // consume
    }

    private func moveSelected(dx: Double, dy: Double) {
        guard let id = selectedZoneID,
              let idx = editingLayout.zones.firstIndex(where: { $0.id == id }) else { return }
        let f = editingLayout.zones[idx].frame.cgRect
        let nx = max(0, min(1 - f.width,  f.minX + dx))
        let ny = max(0, min(1 - f.height, f.minY + dy))
        let candidate = CGRect(x: nx, y: ny, width: f.width, height: f.height)
        guard !editingLayout.overlapsAnyZone(candidate, excluding: id) else { return }
        editingLayout.zones[idx].frame = CodableRect(candidate)
        pushHistory()
    }

    private func splitH() {
        guard let id = selectedZoneID,
              let idx = editingLayout.zones.firstIndex(where: { $0.id == id }) else { return }
        let zone = editingLayout.zones[idx]
        let r = zone.frame.cgRect
        var z1 = zone
        z1.frame = CodableRect(x: r.minX, y: r.minY, width: r.width / 2, height: r.height)
        let z2 = Zone(frame: CodableRect(x: r.midX, y: r.minY, width: r.width / 2, height: r.height),
                      colorIndex: (zone.colorIndex + 1) % 8)
        editingLayout.zones[idx] = z1
        editingLayout.zones.insert(z2, at: idx + 1)
        selectedZoneID = z1.id
        pushHistory()
    }

    private func splitV() {
        guard let id = selectedZoneID,
              let idx = editingLayout.zones.firstIndex(where: { $0.id == id }) else { return }
        let zone = editingLayout.zones[idx]
        let r = zone.frame.cgRect
        var z1 = zone
        z1.frame = CodableRect(x: r.minX, y: r.minY, width: r.width, height: r.height / 2)
        let z2 = Zone(frame: CodableRect(x: r.minX, y: r.midY, width: r.width, height: r.height / 2),
                      colorIndex: (zone.colorIndex + 1) % 8)
        editingLayout.zones[idx] = z1
        editingLayout.zones.insert(z2, at: idx + 1)
        selectedZoneID = z1.id
        pushHistory()
    }

    private func deleteSelected() {
        guard let id = selectedZoneID else { return }
        // Let ZoneCanvasView handle with absorption — call directly on body
        guard editingLayout.zones.count > 1 else { return }
        let r = editingLayout.zones.first(where: { $0.id == id })?.frame.cgRect
        guard let r else { return }
        let eps = 0.018
        var bestIdx: Int? = nil
        var bestArea: Double = -1
        for (i, other) in editingLayout.zones.enumerated() {
            guard other.id != id else { continue }
            let o = other.frame.cgRect
            let area = o.width * o.height
            let adj = (abs(o.minX - r.maxX) < eps && o.minY < r.maxY && o.maxY > r.minY) ||
                      (abs(o.maxX - r.minX) < eps && o.minY < r.maxY && o.maxY > r.minY) ||
                      (abs(o.minY - r.maxY) < eps && o.minX < r.maxX && o.maxX > r.minX) ||
                      (abs(o.maxY - r.minY) < eps && o.minX < r.maxX && o.maxX > r.minX)
            if adj && area > bestArea { bestArea = area; bestIdx = i }
        }
        if let idx = bestIdx {
            let merged = editingLayout.zones[idx].frame.cgRect.union(r)
            var tempZones = editingLayout.zones
            tempZones[idx].frame = CodableRect(merged)
            tempZones.removeAll { $0.id == id }
            let hasOverlap = tempZones.enumerated().contains { (i, a) in
                tempZones.enumerated().contains { (j, b) in
                    guard i < j else { return false }
                    let ai = a.frame.cgRect.insetBy(dx: 0.001, dy: 0.001)
                    let bi = b.frame.cgRect.insetBy(dx: 0.001, dy: 0.001)
                    return ai.intersects(bi)
                }
            }
            if !hasOverlap {
                editingLayout.zones = tempZones
            } else {
                editingLayout.zones.removeAll { $0.id == id }
            }
        } else {
            editingLayout.zones.removeAll { $0.id == id }
        }
        selectedZoneID = nil
        pushHistory()
    }

    private func duplicateSelected() {
        guard let id = selectedZoneID,
              let zone = editingLayout.zones.first(where: { $0.id == id }) else { return }
        var copy = zone
        copy.id = UUID()
        let f = zone.frame.cgRect

        // Minor2: まず論理的な隣接位置を優先候補として試し、
        // それが無理なら 5% グリッドで全探索（最大 20×20 = 400 候補）
        let priorityCandidates: [CGRect] = [
            CGRect(x: min(1 - f.width, f.maxX), y: f.minY,              width: f.width, height: f.height), // 右
            CGRect(x: f.minX,                   y: min(1 - f.height, f.maxY), width: f.width, height: f.height), // 下
            CGRect(x: max(0, f.minX - f.width), y: f.minY,              width: f.width, height: f.height), // 左
            CGRect(x: f.minX,                   y: max(0, f.minY - f.height), width: f.width, height: f.height), // 上
        ]

        var placedFrame: CGRect? = priorityCandidates.first {
            !editingLayout.overlapsAnyZone($0, excluding: copy.id)
        }

        if placedFrame == nil {
            let step = 0.05
            outer: for dy in stride(from: 0.0, through: 1.0, by: step) {
                for dx in stride(from: 0.0, through: 1.0, by: step) {
                    let nx = min(1 - f.width,  f.minX + dx)
                    let ny = min(1 - f.height, f.minY + dy)
                    let candidate = CGRect(x: nx, y: ny, width: f.width, height: f.height)
                    if !editingLayout.overlapsAnyZone(candidate, excluding: copy.id) {
                        placedFrame = candidate
                        break outer
                    }
                }
            }
        }
        guard let placedFrame else { return }

        copy.frame = CodableRect(placedFrame)
        copy.colorIndex = (zone.colorIndex + 1) % 8
        editingLayout.zones.append(copy)
        selectedZoneID = copy.id
        pushHistory()
    }

    private func isTextInputActive() -> Bool {
        guard let responder = NSApp.keyWindow?.firstResponder else { return false }
        return responder is NSTextView || responder is NSTextField
    }

    // MARK: - Store sync

    private func syncFromStore() {
        if let l = layoutStore.activeLayout {
            editingLayout = l
            isNewLayout = false
        }
        seedHistory()
    }

    private func newLayout() {
        editingLayout = Layout(name: "New Layout", zones: [
            Zone(frame: CodableRect(x: 0,   y: 0, width: 0.5, height: 1), colorIndex: 0),
            Zone(frame: CodableRect(x: 0.5, y: 0, width: 0.5, height: 1), colorIndex: 1),
        ])
        isNewLayout = true
        selectedZoneID = nil
        seedHistory()
    }

    private func applyTemplate(_ template: Layout) {
        var copy = template
        copy.id = UUID()
        copy.isTemplate = false
        editingLayout = copy
        isNewLayout = true
        selectedZoneID = nil
        seedHistory()
    }

    private func testOverlay() {
        OverlayWindowController.shared.show(layout: editingLayout)
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
            OverlayWindowController.shared.hide()
        }
    }

    private func saveAndActivate() {
        if isNewLayout {
            layoutStore.add(editingLayout)
        } else {
            layoutStore.update(editingLayout)
        }
        layoutStore.activate(editingLayout)
        SnapEngine.shared.updateLayout(editingLayout)
        isNewLayout = false
    }
}

// MARK: - SidePanelRow

struct SidePanelRow: View {
    let layout: Layout
    var isActive: Bool = false
    var onTap:    () -> Void
    var onDelete: (() -> Void)? = nil

    @State private var isHovered      = false
    @State private var showBigPreview = false

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 10) {
                LayoutPreviewView(layout: layout)
                    .frame(width: 52, height: 34)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4)
                            .stroke(isActive ? Color.accentColor : .clear, lineWidth: 2)
                    )
                    .popover(isPresented: $showBigPreview, arrowEdge: .trailing) {
                        LayoutPreviewView(layout: layout)
                            .frame(width: 220, height: 140)
                            .padding(12)
                    }

                Text(layout.name).font(.system(size: 12))
                Spacer()
                if isActive {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10)).foregroundColor(.accentColor)
                }
                if isHovered, let del = onDelete {
                    Button { del() } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11)).foregroundColor(.red.opacity(0.75))
                    }
                    .buttonStyle(.plain).help("Delete")
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 6)
                .fill(isHovered ? Color.primary.opacity(0.06) : .clear))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .onHover { h in
            withAnimation(.easeInOut(duration: 0.1)) { isHovered = h }
            // Show big preview with a tiny delay to avoid flicker
            if h {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                    if isHovered { showBigPreview = true }
                }
            } else {
                showBigPreview = false
            }
        }
    }
}
