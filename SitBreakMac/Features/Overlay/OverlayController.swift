import AppKit
import SitBreakCore

/// One opaque, all-Spaces lock screen per display.
@MainActor
final class OverlayController: NSObject, OverlayPresenting {
    var onSkipHoldChanged: ((Bool) -> Void)?
    var onSkipHoldCompleted: (() -> Void)?

    private let model = OverlayModel()
    private var windows: [ObjectIdentifier: OverlayWindow] = [:]
    private var breakActive = false
    private var didPresentBreak = false

    @MainActor
    override init() {
        super.init()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        model.onSkipHoldChanged = { [weak self] holding in
            Task { @MainActor in
                self?.onSkipHoldChanged?(holding)
            }
        }
        model.onSkipHoldCompleted = { [weak self] in
            Task { @MainActor in
                self?.onSkipHoldCompleted?()
            }
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private nonisolated func screensChanged() {
        Task { @MainActor in
            self.rebuildWindowsIfNeeded()
        }
    }

    func sync(
        phase: SitBreakPhase,
        skipHoldProgress: Double,
        settings: SitBreakSettings,
        skipHoldDuration: TimeInterval,
        liveSteps: Int
    ) {
        let active = phase == .activeBreak
        model.skipHoldProgress = skipHoldProgress
        model.settings = settings
        model.skipHoldDuration = skipHoldDuration
        model.liveSteps = liveSteps
        breakActive = active
        if active {
            let firstFrame = !didPresentBreak || windows.isEmpty
            didPresentBreak = true
            if firstFrame {
                rebuildWindowsIfNeeded()
                for window in windows.values {
                    window.ignoresMouseEvents = false
                    window.acceptsMouseMovedEvents = true
                    window.makeKeyAndOrderFront(nil)
                }
                NSApp.activate(ignoringOtherApps: true)
            }
        } else if didPresentBreak {
            didPresentBreak = false
            hideAll()
        }
    }

    func reassertPresentation() {
        guard breakActive else { return }
        didPresentBreak = true
        rebuildWindowsIfNeeded()
        for window in windows.values {
            window.ignoresMouseEvents = false
            window.acceptsMouseMovedEvents = true
            window.orderFrontRegardless()
            window.makeKeyAndOrderFront(nil)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    private func rebuildWindowsIfNeeded() {
        guard breakActive else { return }
        let screens = NSScreen.screens
        var seen: Set<ObjectIdentifier> = []
        for screen in screens {
            let id = ObjectIdentifier(screen)
            seen.insert(id)
            if windows[id] == nil {
                windows[id] = OverlayWindow(screen: screen, model: model)
            }
            windows[id]?.reposition(on: screen)
            windows[id]?.orderFrontRegardless()
            windows[id]?.makeKey()
        }
        for key in windows.keys where !seen.contains(key) {
            windows[key]?.orderOut(nil)
            windows[key] = nil
        }
    }

    private func hideAll() {
        for window in windows.values {
            window.orderOut(nil)
        }
        windows.removeAll()
    }
}
