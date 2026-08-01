import SwiftUI
import AppKit

// MARK: - MenuBarView

struct MenuBarView: View {
    @EnvironmentObject var layoutStore: LayoutStore
    @EnvironmentObject var appConfig: AppConfig

    var onOpenEditor: () -> Void
    var onOpenSettings: () -> Void
    var onQuit: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            layoutList
            Divider()
            footer
        }
        .frame(width: 280)
        .background(.ultraThinMaterial)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "rectangle.3.group")
                .font(.system(size: 15, weight: .semibold))
                .foregroundColor(.accentColor)
            Text("PaneGrid")
                .font(.system(size: 14, weight: .semibold))
            Spacer()
            Toggle("", isOn: $appConfig.snapEnabled)
                .toggleStyle(.switch)
                .scaleEffect(0.75)
                .help(appConfig.snapEnabled ? "Snap ON" : "Snap OFF")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    // MARK: Layout List

    private var layoutList: some View {
        ScrollView {
            VStack(spacing: 2) {
                ForEach(layoutStore.layouts) { layout in
                    LayoutRowView(
                        layout: layout,
                        isActive: layout.id == layoutStore.activeLayoutID
                    ) {
                        withAnimation(.easeInOut(duration: 0.15)) {
                            layoutStore.activate(layout)
                        }
                        SnapEngine.shared.updateLayout(layout)
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .frame(maxHeight: 240)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 0) {
            Button(action: onOpenEditor) {
                Label("Zone Editor", systemImage: "grid")
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
            }
            .buttonStyle(.plain)
            .contentShape(Rectangle())

            Divider().frame(height: 20)

            Button(action: onOpenSettings) {
                Image(systemName: "gear")
                    .font(.system(size: 14))
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .help("Settings")

            Divider().frame(height: 20)

            Button(action: onQuit) {
                Image(systemName: "power")
                    .font(.system(size: 13))
                    .frame(width: 40, height: 40)
            }
            .buttonStyle(.plain)
            .help("Quit PaneGrid")
        }
    }
}

// MARK: - LayoutRowView

struct LayoutRowView: View {
    let layout: Layout
    let isActive: Bool
    var onTap: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 10) {
            LayoutPreviewView(layout: layout)
                .frame(width: 60, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 4))

            VStack(alignment: .leading, spacing: 2) {
                Text(layout.name)
                    .font(.system(size: 13, weight: isActive ? .semibold : .regular))
                Text("\(layout.zones.count) zones")
                    .font(.system(size: 10))
                    .foregroundColor(.secondary)
            }

            Spacer()

            if isActive {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.accentColor)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 7)
                .fill(isHovered ? Color.primary.opacity(0.07) : .clear)
        )
        .contentShape(RoundedRectangle(cornerRadius: 7))
        .onTapGesture(perform: onTap)
        .onHover { h in withAnimation(.easeInOut(duration: 0.1)) { isHovered = h } }
    }
}

// MARK: - LayoutPreviewView (shared)

struct LayoutPreviewView: View {
    let layout: Layout

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.primary.opacity(0.07))

                ForEach(layout.zones.indices, id: \.self) { i in
                    let zone = layout.zones[i]
                    let r = zone.frame.cgRect
                    let c = zone.color
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color(red: c.red, green: c.green, blue: c.blue).opacity(0.85))
                        .frame(
                            width:  max(1, r.width  * geo.size.width  - 1),
                            height: max(1, r.height * geo.size.height - 1)
                        )
                        .offset(
                            x: r.minX * geo.size.width  + 0.5,
                            y: r.minY * geo.size.height + 0.5
                        )
                }
            }
        }
    }
}
