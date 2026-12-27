import AppKit
import SwiftUI

/// Opaque paper lock screen. A vibrancy blur sits under the type and drops it below WCAG.
final class OverlayWindow: NSWindow {
    private let hostingView: NSHostingView<OverlayView>

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    @MainActor
    init(screen: NSScreen, model: OverlayModel) {
        let hostingView = NSHostingView(rootView: OverlayView(model: model))
        self.hostingView = hostingView
        super.init(
            contentRect: screen.frame,
            styleMask: [.borderless, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        setFrameOrigin(screen.frame.origin)
        setContentSize(screen.frame.size)
        isOpaque = true
        backgroundColor = NSColor(srgbRed: 247 / 255, green: 246 / 255, blue: 242 / 255, alpha: 1)
        hasShadow = false
        ignoresMouseEvents = false
        acceptsMouseMovedEvents = true
        level = .screenSaver
        collectionBehavior = [
            .canJoinAllSpaces,
            .fullScreenAuxiliary,
            .stationary,
            .ignoresCycle,
        ]
        hidesOnDeactivate = false
        canHide = false
        isReleasedWhenClosed = false
        isMovable = false
        animationBehavior = .none
        sharingType = .none

        contentView = hostingView
        makeFirstResponder(hostingView)
    }

    func reposition(on screen: NSScreen) {
        setFrame(screen.frame, display: true)
    }
}
