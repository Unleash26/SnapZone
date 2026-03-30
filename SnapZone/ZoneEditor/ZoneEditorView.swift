import SwiftUI

struct ZoneEditorView: View {
    @EnvironmentObject var layoutStore: LayoutStore
    @EnvironmentObject var appConfig: AppConfig

    @State private var editingLayout: Layout = LayoutTemplates.half
    @State private var isNewLayout = false
    @State private var selectedZoneID: UUID? = nil

    // 未保存変更の検知
    private var hasUnsavedChanges: Bool {
        if isNewLayout { return !editingLayout.zones.isEmpty }
        guard let stored = layoutStore.layouts.first(where: { $0.id == editingLayout.id }) else { return false }
        return stored != editingLayout
    }

    var body: some View {
        HSplitView {
            sidePanel
                .frame(minWidth: 200, idealWidth: 220, maxWidth: 260)

            VStack(spacing: 0) {
                canvasArea
                Divider()
                controlsBar
                    .frame(height: 52)
            }
        }
        .onAppear { syncFromStore() }
        .onChange(of: layoutStore.activeLayoutID) { _ in syncFromStore() }
    }

    // MARK: - Side Panel

    private var sidePanel: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("レイアウト")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.secondary)
                .padding(.horizontal, 16)
                .padding(.top, 16)
                .padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 2) {
                    // New layout button
                    Button(action: newLayout) {
                        HStack {
                            Image(systemName: "plus.circle.fill").foregroundColor(.accentColor)
                            Text("新規作成").font(.system(size: 13))
                            Spacer()
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.accentColor.opacity(0.1)))
                    }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 4)

                    sectionHeader("テンプレート")
                    ForEach(LayoutTemplates.all) { t in
                        SidePanelRow(layout: t, isActive: false) { applyTemplate(t) }
                    }

                    let customs = layoutStore.layouts.filter { !$0.isTemplate }
                    if !customs.isEmpty {
                        sectionHeader("カスタム")
                        ForEach(customs) { l in
                            SidePanelRow(
                                layout: l,
                                isActive: l.id == layoutStore.activeLayoutID,
                                onTap: {
                                    editingLayout = l
                                    isNewLayout = false
                                },
                                onDelete: {
                                    layoutStore.delete(l.id)
                                    // 削除したものを編集中なら新規に切り替え
                                    if editingLayout.id == l.id {
                                        newLayout()
                                    }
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
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 2)
    }

    // MARK: - Canvas

    private var canvasArea: some View {
        GeometryReader { geo in
            ZStack {
                Color(nsColor: .windowBackgroundColor)
                // Screen-like container
                RoundedRectangle(cornerRadius: 10)
                    .fill(Color.primary.opacity(0.04))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.primary.opacity(0.08), lineWidth: 1))
                    .padding(24)

                ZoneCanvasView(
                    layout: $editingLayout,
                    selectedZoneID: $selectedZoneID
                )
                .padding(24)
            }
        }
    }

    // MARK: - Controls Bar

    private var controlsBar: some View {
        HStack(spacing: 12) {
            TextField("レイアウト名", text: $editingLayout.name)
                .textFieldStyle(.roundedBorder)
                .frame(width: 180)

            if let id = selectedZoneID, let zone = editingLayout.zones.first(where: { $0.id == id }) {
                let r = zone.frame.cgRect
                Text(String(format: "W:%.0f%%  H:%.0f%%", r.width * 100, r.height * 100))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(.secondary)
            }

            Spacer()

            // 未保存バッジ
            if hasUnsavedChanges {
                HStack(spacing: 4) {
                    Circle()
                        .fill(Color.orange)
                        .frame(width: 7, height: 7)
                    Text("未保存")
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
                .transition(.opacity.combined(with: .scale))
            }

            Button("テスト") { testOverlay() }
                .buttonStyle(.bordered)

            Button("保存 & 適用") { saveAndActivate() }
                .buttonStyle(.borderedProminent)
                .disabled(!hasUnsavedChanges)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .animation(.easeInOut(duration: 0.2), value: hasUnsavedChanges)
    }

    // MARK: - Actions

    private func syncFromStore() {
        if let l = layoutStore.activeLayout {
            editingLayout = l; isNewLayout = false
        }
    }

    private func newLayout() {
        editingLayout = Layout(name: "New Layout", zones: [
            Zone(frame: CodableRect(x: 0, y: 0, width: 0.5, height: 1), colorIndex: 0),
            Zone(frame: CodableRect(x: 0.5, y: 0, width: 0.5, height: 1), colorIndex: 1),
        ])
        isNewLayout = true
        selectedZoneID = nil
    }

    private func applyTemplate(_ template: Layout) {
        var copy = template
        copy.id = UUID()
        copy.isTemplate = false
        copy.name = template.name
        editingLayout = copy
        isNewLayout = true
        selectedZoneID = nil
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
    var onTap: () -> Void
    var onDelete: (() -> Void)? = nil   // カスタムレイアウトのみ渡す

    @State private var isHovered = false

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
                Text(layout.name).font(.system(size: 12))
                Spacer()
                if isActive {
                    Image(systemName: "checkmark").font(.system(size: 10)).foregroundColor(.accentColor)
                }
                // ホバー時に削除ボタンを表示（カスタムレイアウトのみ）
                if isHovered, let del = onDelete {
                    Button {
                        del()
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 11))
                            .foregroundColor(.red.opacity(0.75))
                    }
                    .buttonStyle(.plain)
                    .help("削除")
                    .transition(.opacity.combined(with: .scale(scale: 0.8)))
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(RoundedRectangle(cornerRadius: 6).fill(isHovered ? Color.primary.opacity(0.06) : .clear))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 8)
        .onHover { h in withAnimation(.easeInOut(duration: 0.1)) { isHovered = h } }
    }
}
