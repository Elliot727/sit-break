import SitBreakCore
import SwiftUI

struct ConnectionStatus: View {
    var presence: MacPresence
    @State private var dimmed = false

    var body: some View {
        HStack(spacing: SitBreakSpace.xs) {
            Circle()
                .fill(presence == .online || presence == .searching ? WatchColor.ink : WatchColor.offline)
                .frame(width: SitBreakSpace.sm, height: SitBreakSpace.sm)
                .opacity(presence == .searching && dimmed ? SitBreakLayout.dimmed : 1)
            Text(chipTitle)
                .font(.system(size: SitBreakType.caption, weight: .medium))
                .foregroundStyle(WatchColor.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, SitBreakSpace.sm)
        .padding(.vertical, SitBreakSpace.xs)
        .background(WatchColor.surface, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(presence == .online ? "Linked" : chipTitle)
        .onAppear { dimmed = presence == .searching }
        .onChange(of: presence) { _, next in
            dimmed = next == .searching
        }
        .animation(
            presence == .searching ? .easeInOut(duration: SitBreakLayout.pulse).repeatForever(autoreverses: true) : .default,
            value: dimmed
        )
    }

    private var chipTitle: String {
        switch presence {
        case .online: "Linked"
        case .searching: "Looking"
        default: "Offline"
        }
    }
}
