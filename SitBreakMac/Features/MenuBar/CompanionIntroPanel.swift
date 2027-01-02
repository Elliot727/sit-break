import AppKit
import SitBreakCore
import SwiftUI

/// Rounded paper window, centered. Closes only from its button.
@MainActor
final class CompanionIntroPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    init(model: AppModel, onClose: @escaping () -> Void) {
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
        let host = NSHostingView(
            rootView: CompanionIntroView(onClose: onClose).environment(model)
        )
        // A fitting-size update during this layout is the main-thread crash.
        host.sizingOptions = []
        host.frame = NSRect(origin: .zero, size: size)
        host.autoresizingMask = [.width, .height]
        contentView = host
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
    static let cardHeight: CGFloat = 340
    /// Clear margin so the shadow is inside the window and does not clip.
    static let shadowRoom: CGFloat = 32
    static var windowWidth: CGFloat { cardWidth + shadowRoom * 2 }
    static var windowHeight: CGFloat { cardHeight + shadowRoom * 2 }

    var onClose: () -> Void
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .center, spacing: SitBreakSpace.lg) {
            Text(model.pairingCode ?? "Pair this Mac")
                .font(model.pairingCode == nil ? .title2.weight(.semibold) : .largeTitle.monospacedDigit().weight(.semibold))
                .foregroundStyle(SitBreakStyle.ink)
                .multilineTextAlignment(.center)
            Text(detail)
                .font(.body)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.center)
            if model.pairingCode == nil {
                Text("Waiting for your iPhone or Watch. \(model.pairingSecondsRemaining)s left.")
                    .font(.body.monospacedDigit())
                    .foregroundStyle(SitBreakStyle.secondaryInk)
            }
            Spacer(minLength: 0)
            actions
        }
        .padding(SitBreakSpace.xxl)
        .frame(width: Self.cardWidth, height: Self.cardHeight)
        .background(SitBreakStyle.canvas)
        .clipShape(RoundedRectangle(cornerRadius: SitBreakSpace.lg, style: .continuous))
        .shadow(color: .black.opacity(SitBreakLayout.dimmed), radius: SitBreakSpace.xl, y: SitBreakSpace.sm)
        .frame(width: Self.windowWidth, height: Self.windowHeight)
        .preferredColorScheme(.light)
        .onAppear {
            Task { @MainActor in
                model.beginPairingWindow()
            }
        }
        .onChange(of: model.phoneLinked) { _, linked in
            guard linked else { return }
            Task { @MainActor in
                model.dismissCompanionIntro()
                onClose()
            }
        }
    }

    private var detail: String {
        if model.pairingCode == nil {
            return "Open Take a Lap on your iPhone or Apple Watch and keep it nearby."
        }
        return "Allow only if this number matches the phone or Watch. The key is sent after Allow."
    }

    @ViewBuilder
    private var actions: some View {
        if model.pairingCode == nil {
            Button("Not now") {
                model.cancelPairingWindow()
                model.dismissCompanionIntro()
                onClose()
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, SitBreakSpace.md)
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: SitBreakRadius.md))
            .tint(SitBreakStyle.ink)
        } else {
            HStack(spacing: SitBreakSpace.md) {
                Button("Deny") {
                    model.denyPendingPairing()
                }
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, SitBreakSpace.md)
                .buttonStyle(.bordered)
                .buttonBorderShape(.roundedRectangle(radius: SitBreakRadius.md))
                Button("Allow") {
                    model.allowPendingPairing()
                }
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, SitBreakSpace.md)
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.roundedRectangle(radius: SitBreakRadius.md))
                .tint(SitBreakStyle.ink)
            }
        }
    }
}
