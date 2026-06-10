import AppKit
import CoreGraphics

/// CGEventTap でグローバルマウスイベントを監視し、Shift+ドラッグ時にスナップエンジンを駆動する
final class EventTapManager {
    static let shared = EventTapManager()

    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var globalMonitor: Any?
    private var lastAccessibilityPromptAt: CFAbsoluteTime = 0
    private let accessibilityPromptCooldown: CFAbsoluteTime = 2.0
    private var lastEventTapTime: CFAbsoluteTime = 0
    private let eventTapFreshInterval: CFAbsoluteTime = 0.25
    private var isShiftDown = false
    private var isDragging = false
    private var draggedWindowRef: AXUIElement?
    private var dragStartPoint: CGPoint = .zero
    private var dragStartWindowOrigin: CGPoint?
    private let windowMoveThreshold: CGFloat = 4

    private init() {}

    // MARK: - Start / Stop

    func start() {
        guard AXIsProcessTrusted() else {
            requestAccessibilityPromptIfNeeded()
            print("[PaneGrid] Accessibility permission not granted. EventTap not started. App path=\(Bundle.main.bundlePath)")
            return
        }
        guard eventTap == nil else {
            startFallbackMonitorIfNeeded()
            return
        }

        let mask: CGEventMask =
            (1 << CGEventType.leftMouseDown.rawValue)   |
            (1 << CGEventType.leftMouseDragged.rawValue) |
            (1 << CGEventType.leftMouseUp.rawValue)      |
            (1 << CGEventType.flagsChanged.rawValue)

        let selfPtr = Unmanaged.passUnretained(self).toOpaque()

        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            // We only observe events and never mutate/suppress them.
            // Using listenOnly avoids globally blocking user input even if callbacks stall.
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { proxy, type, event, userInfo -> Unmanaged<CGEvent>? in
                guard let ptr = userInfo else { return Unmanaged.passUnretained(event) }
                let mgr = Unmanaged<EventTapManager>.fromOpaque(ptr).takeUnretainedValue()
                mgr.handle(proxy: proxy, type: type, event: event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: selfPtr
        ) else {
            print("[PaneGrid] Failed to create CGEventTap.")
            startFallbackMonitorIfNeeded()
            return
        }

        let src = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = src
        startFallbackMonitorIfNeeded()
        print("[PaneGrid] EventTap started.")
    }

    func requestAccessibilityPromptIfNeeded(force: Bool = false) {
        guard !AXIsProcessTrusted() else { return }
        let now = CFAbsoluteTimeGetCurrent()
        if !force && (now - lastAccessibilityPromptAt) < accessibilityPromptCooldown {
            return
        }
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
        lastAccessibilityPromptAt = now
    }

    func stop() {
        if let tap = eventTap {
            CGEvent.tapEnable(tap: tap, enable: false)
        }
        if let src = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), src, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        stopFallbackMonitor()
    }

    // MARK: - Event Handling

    private func handle(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent) {
        guard AppConfig.shared.snapEnabled else { return }
        // If accessibility permission is revoked while running, immediately stop using AX-dependent flow.
        // This keeps the app from repeatedly running expensive failing AX calls on every input event.
        guard AXIsProcessTrusted() else {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.endSnap()
                self.stop()
            }
            return
        }
        lastEventTapTime = CFAbsoluteTimeGetCurrent()

        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }

        case .flagsChanged:
            isShiftDown = isSnapModifierPressed(in: event)
            if !isShiftDown && isDragging {
                dispatchMain { [weak self] in self?.endSnap() }
            }

        case .leftMouseDown:
            let point = event.location
            dragStartPoint = point
            dispatchMain { [weak self] in
                guard let self else { return }
                self.draggedWindowRef = WindowMover.shared.windowElement(at: point)
                self.dragStartWindowOrigin = self.draggedWindowRef.flatMap { WindowMover.shared.windowPosition(of: $0) }
            }

        case .leftMouseDragged:
            isShiftDown = isSnapModifierPressed(in: event)
            guard isShiftDown else {
                // Shift を離した場合、ドラッグ中であればスナップを終了
                if isDragging {
                    dispatchMain { [weak self] in self?.endSnap() }
                }
                return
            }
            guard isPrimaryMouseButtonDown() else {
                if isDragging {
                    dispatchMain { [weak self] in self?.endSnap() }
                }
                return
            }
            let point = event.location

            if !isDragging {
                dispatchMain { [weak self] in
                    guard let self else { return }
                    self.prepareDragContextIfNeeded(at: point)
                    guard let winRef = self.draggedWindowRef,
                          self.isWindowActuallyMoving(winRef) else { return }
                    self.isDragging = true
                    OverlayWindowController.shared.showForSnap()
                }
            } else {
                dispatchMain {
                    Task { @MainActor in
                        SnapEngine.shared.updateHover(at: point)
                    }
                }
            }

        case .leftMouseUp:
            let point = event.location
            isShiftDown = isSnapModifierPressed(in: event)
            let wasDragging  = isDragging
            let wasShiftDown = isShiftDown
            dispatchMain { [weak self] in
                guard let self else { return }
                if wasDragging && wasShiftDown {
                    Task { @MainActor [weak self] in self?.commitSnap(at: point) }
                } else {
                    self.endSnap()
                }
            }

        default:
            break
        }
    }

    private func endSnap() {
        isDragging = false
        draggedWindowRef = nil
        dragStartPoint = .zero
        dragStartWindowOrigin = nil
        OverlayWindowController.shared.hide()
    }

    @MainActor private func commitSnap(at point: CGPoint) {
        defer { endSnap() }
        let winRef = draggedWindowRef ?? WindowMover.shared.windowElement(at: point)
        guard let winRef,
              let zone = SnapEngine.shared.hitZone(at: point) else {
            return
        }
        WindowMover.shared.move(window: winRef, to: zone)
    }

    private func isSnapModifierPressed(in event: CGEvent) -> Bool {
        let sessionFlags = CGEventSource.flagsState(.combinedSessionState)
        let localFlags = event.flags

        let configured = localFlags.contains(AppConfig.shared.snapModifier.cgFlag) ||
            sessionFlags.contains(AppConfig.shared.snapModifier.cgFlag)

        // Shift-drag is the primary interaction, so keep Shift active while dragging.
        let shiftAlwaysOn = localFlags.contains(.maskShift) || sessionFlags.contains(.maskShift)
        return configured || shiftAlwaysOn
    }

    private func isSnapModifierPressed(in event: NSEvent) -> Bool {
        let live = NSEvent.modifierFlags
        let key: NSEvent.ModifierFlags = {
            switch AppConfig.shared.snapModifier {
            case .shift: return .shift
            case .control: return .control
            case .option: return .option
            }
        }()
        let configured = event.modifierFlags.contains(key) || live.contains(key)
        let shiftAlwaysOn = event.modifierFlags.contains(.shift) || live.contains(.shift)
        return configured || shiftAlwaysOn
    }

    private func startFallbackMonitorIfNeeded() {
        guard globalMonitor == nil else { return }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(
            matching: [.leftMouseDown, .leftMouseDragged, .leftMouseUp, .flagsChanged]
        ) { [weak self] event in
            self?.handleFallback(event: event)
        }
    }

    private func stopFallbackMonitor() {
        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
            globalMonitor = nil
        }
    }

    private func handleFallback(event: NSEvent) {
        guard AppConfig.shared.snapEnabled else { return }
        if CFAbsoluteTimeGetCurrent() - lastEventTapTime < eventTapFreshInterval { return }

        switch event.type {
        case .flagsChanged:
            isShiftDown = isSnapModifierPressed(in: event)
            if !isShiftDown && isDragging {
                endSnap()
            }

        case .leftMouseDown:
            let point = currentPointerInCGEventCoords()
            dragStartPoint = point
            draggedWindowRef = WindowMover.shared.windowElement(at: point)
            dragStartWindowOrigin = draggedWindowRef.flatMap { WindowMover.shared.windowPosition(of: $0) }

        case .leftMouseDragged:
            isShiftDown = isSnapModifierPressed(in: event)
            guard isShiftDown else {
                if isDragging { endSnap() }
                return
            }
            guard isPrimaryMouseButtonDown() else {
                if isDragging { endSnap() }
                return
            }
            let point = currentPointerInCGEventCoords()
            if !isDragging {
                prepareDragContextIfNeeded(at: point)
                guard let winRef = draggedWindowRef,
                      isWindowActuallyMoving(winRef) else { return }
                isDragging = true
                OverlayWindowController.shared.showForSnap()
            } else {
                Task { @MainActor in
                    SnapEngine.shared.updateHover(at: point)
                }
            }

        case .leftMouseUp:
            let point = currentPointerInCGEventCoords()
            isShiftDown = isSnapModifierPressed(in: event)
            let wasDragging = isDragging
            let wasShiftDown = isShiftDown
            if wasDragging && wasShiftDown {
                Task { @MainActor [weak self] in self?.commitSnap(at: point) }
            } else {
                endSnap()
            }

        default:
            break
        }
    }

    private func currentPointerInCGEventCoords() -> CGPoint {
        let p = NSEvent.mouseLocation // AppKit global (left-bottom origin)
        let primaryH = NSScreen.screens.first?.frame.height ?? 0
        return CGPoint(x: p.x, y: primaryH - p.y) // CGEvent global (left-top origin)
    }

    private func prepareDragContextIfNeeded(at point: CGPoint) {
        if dragStartPoint == .zero {
            dragStartPoint = point
        }
        if draggedWindowRef == nil {
            draggedWindowRef = WindowMover.shared.windowElement(at: dragStartPoint)
                ?? WindowMover.shared.windowElement(at: point)
        }
        if dragStartWindowOrigin == nil, let winRef = draggedWindowRef {
            dragStartWindowOrigin = WindowMover.shared.windowPosition(of: winRef)
        }
    }

    private func isWindowActuallyMoving(_ window: AXUIElement) -> Bool {
        guard let start = dragStartWindowOrigin,
              let current = WindowMover.shared.windowPosition(of: window) else { return false }
        return abs(current.x - start.x) >= windowMoveThreshold ||
               abs(current.y - start.y) >= windowMoveThreshold
    }

    private func isPrimaryMouseButtonDown() -> Bool {
        CGEventSource.buttonState(.combinedSessionState, button: .left) ||
        (NSEvent.pressedMouseButtons & 1) != 0
    }

    /// メインスレッドに安全にディスパッチする。
    /// CGEventTap コールバックはメインスレッドで呼ばれることが多いため、
    /// DispatchQueue.main.sync だとデッドロックする。
    /// すでにメインスレッドならそのまま実行、そうでなければ async で実行する。
    private func dispatchMain(_ block: @escaping () -> Void) {
        if Thread.isMainThread {
            block()
        } else {
            DispatchQueue.main.async(execute: block)
        }
    }
}
