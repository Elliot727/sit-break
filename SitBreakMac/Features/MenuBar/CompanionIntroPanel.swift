import AppKit
import SitBreakCore
import SwiftUI

/// Rounded paper window, centered. Closes only from its button.
@MainActor
final class CompanionIntroPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(model: AppModel, onClose: @escaping () -> Void) {
        let host = NSHostingView(
            rootView: CompanionIntroView(onClose: onClose).environment(model)
        )
        let size = NSSize(width: CompanionIntroView.windowWidth, height: CompanionIntroView.windowHeight)
        super.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .floating
        hidesOnDeactivate = false
        isMovable = false
        isReleasedWhenClosed = false
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        contentView = host
        setContentSize(size)
    }

    func centerOnScreen() {
        guard let visible = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame else { return }
        var next = frame
        next.origin.x = visible.midX - next.width / 2
        next.origin.y = visible.midY - next.height / 2
        setFrame(next, display: false)
    }
}

private struct CompanionIntroView: View {
    static let cardWidth: CGFloat = 440
    static let cardHeight: CGFloat = 300
    /// Clear margin so the shadow is inside the window and does not clip.
    static let shadowRoom: CGFloat = 32
    static var windowWidth: CGFloat { cardWidth + shadowRoom * 2 }
    static var windowHeight: CGFloat { cardHeight + shadowRoom * 2 }

    var onClose: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .center, spacing: SitBreakSpace.lg) {
            Text("You need the iPhone app")
                .font(.title2.weight(.semibold))
                .foregroundStyle(SitBreakStyle.ink)
                .multilineTextAlignment(.center)
            Text("This Mac locks after you sit. Walk with Sit Break on your iPhone or Apple Watch to unlock.")
                .font(.body)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text("The Watch app installs with the iPhone app.")
                .font(.body)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("Got it") {
                model.dismissCompanionIntro()
                onClose()
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, SitBreakSpace.md)
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: SitBreakRadius.md))
            .tint(SitBreakStyle.cobalt)
            .keyboardShortcut(.defaultAction)
        }
        .padding(SitBreakSpace.xxl)
        .frame(width: Self.cardWidth, height: Self.cardHeight)
        .background(SitBreakStyle.canvas)
        .clipShape(RoundedRectangle(cornerRadius: SitBreakSpace.lg, style: .continuous))
        .shadow(color: .black.opacity(SitBreakLayout.dimmed), radius: SitBreakSpace.xl, y: SitBreakSpace.sm)
        .frame(width: Self.windowWidth, height: Self.windowHeight)
        .preferredColorScheme(.light)
    }
}
