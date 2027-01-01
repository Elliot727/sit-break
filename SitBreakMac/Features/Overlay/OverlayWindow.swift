import AppKit
import SitBreakCore
import SwiftUI

/// Opaque paper lock screen. A vibrancy blur sits under the type and drops it below WCAG.
@MainActor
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
        let paper = SitBreakColor.canvas
        backgroundColor = NSColor(srgbRed: paper.red, green: paper.green, blue: paper.blue, alpha: paper.alpha)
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
