import SwiftUI
import AppKit
import ServiceManagement

struct SettingsView: View {
    @EnvironmentObject var config: AppConfig
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            generalTab.tabItem { Label("一般", systemImage: "gear") }.tag(0)
            overlayTab.tabItem  { Label("表示", systemImage: "rectangle.dashed") }.tag(1)
            shortcutsTab.tabItem { Label("権限", systemImage: "lock.shield") }.tag(2)
        }
        .padding(20)
        .frame(width: 540, height: 420)
    }

    // MARK: - General Tab

    private var generalTab: some View {
        Form {
            Section("起動") {
                Toggle("ログイン時に起動", isOn: $config.launchAtLogin)
                    .onChange(of: config.launchAtLogin) { _ in applyLoginItem() }
            }
            Section("スナップ操作") {
                Picker("修飾キー", selection: $config.snapModifier) {
                    ForEach(AppConfig.SnapModifier.allCases, id: \.self) { mod in
                        Text(mod.label).tag(mod)
                    }
                }
                .pickerStyle(.segmented)
                Toggle("スナップを有効にする", isOn: $config.snapEnabled)
            }
            Section("ゾーン間隔") {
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
            Section("アニメーション") {
                Picker("速度", selection: $config.animationSpeed) {
                    ForEach(AppConfig.AnimationSpeed.allCases, id: \.self) { s in
                        Text(s.label).tag(s)
                    }
                }
                .pickerStyle(.segmented)
            }
            Section("表示") {
                Toggle("ゾーン番号を表示", isOn: $config.showZoneNumbers)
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
    }

    private var accessibilityStatus: some View {
        let trusted = AXIsProcessTrusted()
        return GroupBox {
            HStack(spacing: 16) {
                Image(systemName: trusted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 28))
                    .foregroundColor(trusted ? .green : .orange)

                VStack(alignment: .leading, spacing: 4) {
                    Text(trusted ? "アクセシビリティ権限あり" : "アクセシビリティ権限が必要")
                        .font(.headline)
                    Text(trusted
                         ? "SnapZoneはウィンドウを制御できます。"
                         : "ウィンドウを制御するには権限が必要です。")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                Spacer()
                if !trusted {
                    Button("設定を開く") {
                        NSWorkspace.shared.open(
                            URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                        )
                    }
                    .buttonStyle(.borderedProminent)
                }
            }
            .padding(8)
        } label: {
            Text("アクセシビリティ権限")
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
            print("[SnapZone] LoginItem error: \(error.localizedDescription)")
        }
    }
}
