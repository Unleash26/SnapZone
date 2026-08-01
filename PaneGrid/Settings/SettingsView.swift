import SwiftUI
import AppKit
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject var config: AppConfig
    @State private var selectedTab = 0
    // Minor1: 権限タブをリアルタイムに更新するための状態
    @State private var isTrusted: Bool = AXIsProcessTrusted()

    var body: some View {
        TabView(selection: $selectedTab) {
            generalTab.tabItem { Label("General", systemImage: "gear") }.tag(0)
            overlayTab.tabItem  { Label("Display", systemImage: "rectangle.dashed") }.tag(1)
            shortcutsTab.tabItem { Label("Permissions", systemImage: "lock.shield") }.tag(2)
        }
        .padding(20)
        .frame(width: 540, height: 420)
    }

    // MARK: - General Tab

    private var generalTab: some View {
        Form {
            Section("Launch") {
                Toggle("Launch at Login", isOn: $config.launchAtLogin)
                    .onChange(of: config.launchAtLogin) { _ in applyLoginItem() }
            }
            Section("Snap Behavior") {
                Picker("Alternative Key", selection: $config.snapModifier) {
                    ForEach(AppConfig.SnapModifier.allCases, id: \.self) { mod in
                        Text(mod.label).tag(mod)
                    }
                }
                .pickerStyle(.segmented)
                Text("Shift always works. Control or Option can also be enabled.")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Toggle("Enable Snapping", isOn: $config.snapEnabled)
            }
            Section("Zone Spacing") {
                HStack {
                    Slider(value: Binding(
                        get: { Double(config.zonePadding) },
                        set: { config.zonePadding = Int($0) }
                    ), in: 0...20, step: 1)
                    Text("\(config.zonePadding) px")
                        .font(.system(size: 12, design: .monospaced))
                        .frame(width: 44)
                }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Overlay Tab

    private var overlayTab: some View {
        Form {
            Section("Animation") {
                Picker("Speed", selection: $config.animationSpeed) {
                    ForEach(AppConfig.AnimationSpeed.allCases, id: \.self) { s in
                        Text(s.label).tag(s)
                    }
                }
                .pickerStyle(.segmented)
            }
            Section("Display") {
                Toggle("Show Zone Numbers", isOn: $config.showZoneNumbers)
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Permissions Tab

    private var shortcutsTab: some View {
        VStack(spacing: 20) {
            accessibilityStatus
            Spacer()
        }
        .padding(.top, 16)
        // Minor1: タブ表示時と、アプリ復帰時に権限状態を更新
        .onAppear { isTrusted = AXIsProcessTrusted() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            isTrusted = AXIsProcessTrusted()
        }
    }

    private var accessibilityStatus: some View {
        // Minor1: AXIsProcessTrusted() を onAppear / 復帰通知で都度チェックして
        // リアルタイムに反映する
        GroupBox {
            HStack(spacing: 16) {
                Image(systemName: isTrusted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(isTrusted ? .green : .orange)

                VStack(alignment: .leading, spacing: 4) {
                    Text(isTrusted ? "Accessibility Granted" : "Accessibility Permission Required")
                        .font(.headline)
                    Text(isTrusted
                         ? "PaneGrid can control your windows."
                         : "Permission is required to control windows.")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if !isTrusted {
                    Button("Open Settings") {
                        EventTapManager.shared.requestAccessibilityPromptIfNeeded(force: true)
                        NSWorkspace.shared.open(
                            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                        )
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(8)
        } label: {
            Text("Accessibility")
                .font(.headline)
        }
        .padding(.horizontal)
    }

    private func applyLoginItem() {
        do {
            if config.launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("[PaneGrid] LoginItem error: \(error.localizedDescription)")
        }
    }
}
