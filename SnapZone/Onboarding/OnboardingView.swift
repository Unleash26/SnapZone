import SwiftUI
import AppKit

struct OnboardingView: View {
    @State private var step = 0
    @State private var accessibilityGranted = AXIsProcessTrusted()
    @State private var selectedTemplateIdx = 0
    @State private var checkTimer: Timer? = nil

    private let steps = ["ようこそ", "権限設定", "レイアウト選択", "使い方"]

    var body: some View {
        VStack(spacing: 0) {
            // Step indicator
            stepIndicator

            Divider()

            // Content
            ZStack {
                stepWelcome.opacity(step == 0 ? 1 : 0)
                stepAccessibility.opacity(step == 1 ? 1 : 0)
                stepTemplate.opacity(step == 2 ? 1 : 0)
                stepUsage.opacity(step == 3 ? 1 : 0)
            }
            .animation(.easeInOut(duration: 0.25), value: step)
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            Divider()

            // Nav buttons
            navButtons
        }
        .frame(width: 620, height: 480)
        .background(Color(nsColor: .windowBackgroundColor))
        .onDisappear { checkTimer?.invalidate() }
    }

    // MARK: - Step Indicator

    private var stepIndicator: some View {
        HStack(spacing: 0) {
            ForEach(steps.indices, id: \.self) { i in
                HStack(spacing: 6) {
                    Circle()
                        .fill(i <= step ? Color.accentColor : Color.secondary.opacity(0.3))
                        .frame(width: 8, height: 8)
                    Text(steps[i])
                        .font(.system(size: 12, weight: i == step ? .semibold : .regular))
                        .foregroundColor(i == step ? .primary : .secondary)
                }
                if i < steps.count - 1 {
                    Rectangle()
                        .fill(Color.secondary.opacity(0.2))
                        .frame(height: 1)
                        .padding(.horizontal, 8)
                }
            }
        }
        .padding(.horizontal, 24)
        .frame(height: 52)
    }

    // MARK: - Steps

    private var stepWelcome: some View {
        VStack(spacing: 20) {
            Image(systemName: "rectangle.3.group")
                .font(.system(size: 64, weight: .light))
                .foregroundStyle(.linearGradient(colors: [.accentColor, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
                .padding(.top, 16)
            Text("SnapZoneへようこそ")
                .font(.system(size: 28, weight: .bold))
            Text("Shift + ドラッグで、カスタムゾーンにウィンドウをスナップ。\nFancyZonesの操作感を、macOSのデザインで。")
                .font(.system(size: 15))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 400)
            Spacer()
        }
        .padding()
    }

    private var stepAccessibility: some View {
        VStack(spacing: 16) {
            Image(systemName: accessibilityGranted ? "checkmark.circle.fill" : "lock.shield")
                .font(.system(size: 52))
                .foregroundColor(accessibilityGranted ? .green : .orange)
                .padding(.top, 16)
            Text(accessibilityGranted ? "権限が付与されました！" : "アクセシビリティ権限が必要です")
                .font(.system(size: 22, weight: .bold))
            Text(accessibilityGranted
                 ? "SnapZoneはウィンドウを制御する準備ができました。"
                 : "ウィンドウの位置・サイズを制御するために\nシステム環境設定でアクセシビリティを許可してください。")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 380)
            if !accessibilityGranted {
                Button("システム環境設定を開く") {
                    NSWorkspace.shared.open(
                        URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!
                    )
                    // Poll for permission grant
                    checkTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { _ in
                        if AXIsProcessTrusted() {
                            accessibilityGranted = true
                            checkTimer?.invalidate()
                            EventTapManager.shared.start()
                        }
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
            Spacer()
        }
        .padding()
    }

    private var stepTemplate: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("レイアウトを選択")
                .font(.system(size: 22, weight: .bold))
                .padding(.top, 16)
                .padding(.horizontal, 24)
            Text("後からゾーンエディタで自由にカスタマイズできます。")
                .font(.system(size: 14))
                .foregroundColor(.secondary)
                .padding(.horizontal, 24)

            // 3列グリッドで5枚全部がウィンドウ内に収まる
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12),
                ],
                spacing: 12
            ) {
                ForEach(LayoutTemplates.all.indices, id: \.self) { i in
                    let t = LayoutTemplates.all[i]
                    TemplateCard(template: t, isSelected: selectedTemplateIdx == i) {
                        selectedTemplateIdx = i
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 4)

            Spacer()
        }
    }

    private var stepUsage: some View {
        VStack(spacing: 20) {
            Image(systemName: "hand.draw")
                .font(.system(size: 52, weight: .light))
                .foregroundColor(.accentColor)
                .padding(.top, 16)
            Text("準備完了！")
                .font(.system(size: 26, weight: .bold))
            VStack(alignment: .leading, spacing: 12) {
                usageRow(icon: "keyboard", text: "⇧ Shift を押しながらウィンドウをドラッグ")
                usageRow(icon: "rectangle.dashed", text: "ゾーンがハイライト表示されます")
                usageRow(icon: "hand.point.up.left", text: "離すとウィンドウがスナップ！")
            }
            .frame(maxWidth: 360)
            Spacer()
        }
        .padding()
    }

    private func usageRow(icon: String, text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 18))
                .foregroundColor(.accentColor)
                .frame(width: 28)
            Text(text).font(.system(size: 14))
        }
    }

    // MARK: - Nav Buttons

    private var navButtons: some View {
        HStack {
            if step > 0 {
                Button("戻る") { step -= 1 }
                    .buttonStyle(.bordered)
            }
            Spacer()
            if step == steps.count - 1 {
                Button("始める！") { finish() }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            } else {
                Button("次へ →") { advance() }
                    .buttonStyle(.borderedProminent)
                    .disabled(step == 1 && !accessibilityGranted)
            }
        }
        .padding(.horizontal, 24)
        .frame(height: 60)
    }

    private func advance() {
        withAnimation { step = min(step + 1, steps.count - 1) }
    }

    private func finish() {
        // Apply selected template
        let template = LayoutTemplates.all[selectedTemplateIdx]
        var layout = template
        layout.id = UUID()
        layout.isTemplate = false
        LayoutStore.shared.add(layout)
        LayoutStore.shared.activate(layout)
        SnapEngine.shared.updateLayout(layout)

        // Close window
        NSApplication.shared.windows
            .first { $0.title == "SnapZoneへようこそ" }?
            .close()
    }
}

// MARK: - TemplateCard

struct TemplateCard: View {
    let template: Layout
    let isSelected: Bool
    var onTap: () -> Void

    var body: some View {
        VStack(spacing: 8) {
            LayoutPreviewView(layout: template)
                .frame(height: 68)           // 横幅はグリッドに任せ、高さだけ固定
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(isSelected ? Color.accentColor : Color.secondary.opacity(0.2),
                                lineWidth: isSelected ? 2.5 : 1)
                )
                .shadow(color: isSelected ? .accentColor.opacity(0.3) : .clear, radius: 6)
            Text(template.name)
                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                .foregroundColor(isSelected ? .accentColor : .primary)
                .lineLimit(1)
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10)
                .fill(isSelected ? Color.accentColor.opacity(0.08) : Color.clear)
        )
        .onTapGesture(perform: onTap)
        .animation(.easeInOut(duration: 0.15), value: isSelected)
    }
}
