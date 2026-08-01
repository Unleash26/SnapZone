import AppKit
import SwiftUI
import ServiceManagement

final class AppDelegate: NSObject, NSApplicationDelegate {

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?

    var zoneEditorWC: ZoneEditorWindowController?
    var settingsWC: SettingsWindowController?
    var onboardingWC: OnboardingWindowController?
    private var permissionRetryTimer: Timer?

    private var isRunningUnitTests: Bool {
        ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
    }

    // MARK: - Lifecycle

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Hosted unit tests should not install global event taps or show permission UI.
        guard !isRunningUnitTests else { return }

        setupMenuBar()
        EventTapManager.shared.start()
        startPermissionRetryIfNeeded()
        checkFirstLaunch()
        // Bug1: SMAppService を UserDefaults の初期値と同期する
        syncLoginItem()
    }

    func applicationDidBecomeActive(_ notification: Notification) {
        guard !isRunningUnitTests else { return }
        EventTapManager.shared.requestAccessibilityPromptIfNeeded()
        EventTapManager.shared.start()
        startPermissionRetryIfNeeded()
    }

    func applicationWillTerminate(_ notification: Notification) {
        permissionRetryTimer?.invalidate()
        permissionRetryTimer = nil
        EventTapManager.shared.stop()
    }

    // MARK: - Menu Bar

    private func setupMenuBar() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem?.button {
            button.image = NSImage(systemSymbolName: "rectangle.3.group", accessibilityDescription: "PaneGrid")
            button.action = #selector(togglePopover)
            button.target = self
        }

        let popover = NSPopover()
        popover.contentSize = NSSize(width: 280, height: 380)
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: MenuBarView(
                onOpenEditor:   { [weak self] in self?.openZoneEditor() },
                onOpenSettings: { [weak self] in self?.openSettings() },
                onQuit:         { NSApp.terminate(nil) }
            )
            .environmentObject(LayoutStore.shared)
            .environmentObject(AppConfig.shared)
        )
        self.popover = popover
    }

    @objc private func togglePopover() {
        guard let button = statusItem?.button, let popover else { return }
        if popover.isShown {
            popover.performClose(nil)
        } else {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            popover.contentViewController?.view.window?.makeKey()
        }
    }

    // MARK: - Window Management

    func openZoneEditor() {
        popover?.performClose(nil)
        if zoneEditorWC == nil { zoneEditorWC = ZoneEditorWindowController() }
        zoneEditorWC?.showWindow(nil)
        zoneEditorWC?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    func openSettings() {
        popover?.performClose(nil)
        if settingsWC == nil { settingsWC = SettingsWindowController() }
        settingsWC?.showWindow(nil)
        settingsWC?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func showOnboarding() {
        if onboardingWC == nil { onboardingWC = OnboardingWindowController() }
        onboardingWC?.showWindow(nil)
        onboardingWC?.window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func checkFirstLaunch() {
        let key = "hasLaunchedBefore"
        if !UserDefaults.standard.bool(forKey: key) {
            UserDefaults.standard.set(true, forKey: key)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in
                self?.showOnboarding()
            }
        }
    }

    private func startPermissionRetryIfNeeded() {
        guard !AXIsProcessTrusted() else {
            permissionRetryTimer?.invalidate()
            permissionRetryTimer = nil
            return
        }
        guard permissionRetryTimer == nil else { return }

        permissionRetryTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            if AXIsProcessTrusted() {
                EventTapManager.shared.start()
                self.permissionRetryTimer?.invalidate()
                self.permissionRetryTimer = nil
            }
        }
    }

    // MARK: - Login Item

    /// UserDefaults に保存済みの launchAtLogin の値を SMAppService に同期する。
    /// アプリ更新後や初回起動後に状態が乖離するのを防ぐ。
    private func syncLoginItem() {
        let shouldLaunch = AppConfig.shared.launchAtLogin
        do {
            let service = SMAppService.mainApp
            let registered = service.status == .enabled
            if shouldLaunch && !registered {
                try service.register()
            } else if !shouldLaunch && registered {
                try service.unregister()
            }
        } catch {
            print("[PaneGrid] syncLoginItem error: \(error.localizedDescription)")
        }
    }
}
