import SwiftUI

// MARK: - ZoneInspectorView

/// 右サイドバー：選択ゾーンの精密編集パネル
struct ZoneInspectorView: View {
    @Binding var layout: Layout
    let selectedZoneID: UUID?
    let onSplitH: () -> Void
    let onSplitV: () -> Void
    let onDelete: () -> Void
    var onCommit: (() -> Void)? = nil

    // MARK: Computed bindings

    private var selectedIndex: Int? {
        guard let id = selectedZoneID else { return nil }
        return layout.zones.firstIndex(where: { $0.id == id })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            inspectorHeader

            if let idx = selectedIndex {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        positionSection(idx: idx)
                        Divider().opacity(0.4)
                        colorSection(idx: idx)
                        Divider().opacity(0.4)
                        actionSection
                    }
                    .padding(14)
                }
            } else {
                emptyState
            }
        }
        .background(.ultraThinMaterial)
    }

    // MARK: - Header

    private var inspectorHeader: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                Text("Inspector")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                Spacer()
                if let idx = selectedIndex {
                    Text("Zone \(idx + 1)")
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundColor(.accentColor)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.accentColor.opacity(0.12))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 14).padding(.bottom, 10)
            Divider()
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: 10) {
            Spacer()
            Image(systemName: "cursorarrow.click")
                .font(.system(size: 28))
                .foregroundColor(.secondary.opacity(0.5))
            Text("Select a Zone")
                .font(.system(size: 12))
                .foregroundColor(.secondary.opacity(0.6))
            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Position / Size Section

    private func positionSection(idx: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("Position / Size", icon: "rectangle.and.pencil.and.ellipsis")

            let f = layout.zones[idx].frame.cgRect

            inspRow(label: "X", value: f.minX) { v in
                let clamped = max(0, min(1 - f.width, v))
                let candidate = CGRect(x: clamped, y: f.minY, width: f.width, height: f.height)
                guard !layout.overlapsAnyZone(candidate, excluding: layout.zones[idx].id) else { return }
                layout.zones[idx].frame = CodableRect(candidate)
                onCommit?()
            }
            inspRow(label: "Y", value: f.minY) { v in
                let clamped = max(0, min(1 - f.height, v))
                let candidate = CGRect(x: f.minX, y: clamped, width: f.width, height: f.height)
                guard !layout.overlapsAnyZone(candidate, excluding: layout.zones[idx].id) else { return }
                layout.zones[idx].frame = CodableRect(candidate)
                onCommit?()
            }
            inspRow(label: "W", value: f.width) { v in
                let clamped = max(0.05, min(1 - f.minX, v))
                let candidate = CGRect(x: f.minX, y: f.minY, width: clamped, height: f.height)
                guard !layout.overlapsAnyZone(candidate, excluding: layout.zones[idx].id) else { return }
                layout.zones[idx].frame = CodableRect(candidate)
                onCommit?()
            }
            inspRow(label: "H", value: f.height) { v in
                let clamped = max(0.05, min(1 - f.minY, v))
                let candidate = CGRect(x: f.minX, y: f.minY, width: f.width, height: clamped)
                guard !layout.overlapsAnyZone(candidate, excluding: layout.zones[idx].id) else { return }
                layout.zones[idx].frame = CodableRect(candidate)
                onCommit?()
            }
        }
    }

    private func inspRow(label: String, value: Double, onChange: @escaping (Double) -> Void) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundColor(.secondary)
                .frame(width: 14, alignment: .leading)

            Slider(
                value: Binding(get: { value }, set: { onChange($0) }),
                in: 0...1, step: 0.05
            )
            .tint(.accentColor)

            // Percent badge
            Text(String(format: "%.0f%%", value * 100))
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(.primary.opacity(0.8))
                .frame(width: 34, alignment: .trailing)
                .padding(.horizontal, 5).padding(.vertical, 2)
                .background(Color.primary.opacity(0.07))
                .clipShape(RoundedRectangle(cornerRadius: 4))
        }
    }

    // MARK: - Color Section

    private func colorSection(idx: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("Color", icon: "paintpalette")

            let cols = CodableColor.zoneColors
            let current = layout.zones[idx].colorIndex

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 6), count: 8), spacing: 6) {
                ForEach(0..<cols.count, id: \.self) { i in
                    let c = cols[i]
                    let selected = current == i
                    Circle()
                        .fill(Color(red: c.red, green: c.green, blue: c.blue))
                        .frame(width: 20, height: 20)
                        .overlay(
                            Circle()
                                .strokeBorder(Color.white, lineWidth: selected ? 2.5 : 0)
                        )
                        .shadow(
                            color: Color(red: c.red, green: c.green, blue: c.blue).opacity(selected ? 0.7 : 0),
                            radius: selected ? 5 : 0
                        )
                        .scaleEffect(selected ? 1.18 : 1.0)
                        .animation(.spring(response: 0.2, dampingFraction: 0.6), value: current)
                        .onTapGesture {
                            layout.zones[idx].colorIndex = i
                            onCommit?()
                        }
                }
            }
        }
    }

    // MARK: - Action Section

    private var actionSection: some View {
        VStack(spacing: 7) {
            sectionLabel("Actions", icon: "square.grid.2x2")

            Button(action: onSplitH) {
                Label("Split Vertically", systemImage: "rectangle.split.2x1")
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)

            Button(action: onSplitV) {
                Label("Split Horizontally", systemImage: "rectangle.split.1x2")
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)

            Button(action: onDelete) {
                Label("Delete Zone", systemImage: "trash")
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.bordered)
            .tint(.red)
        }
    }

    // MARK: - Helpers

    private func sectionLabel(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(.secondary)
    }
}
