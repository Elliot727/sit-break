import SitBreakCore
import SwiftUI

struct LinkChip: View {
    var presence: MacPresence
    @State private var dimmed = false

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(presence == .online || presence == .searching ? PhoneColor.ink : PhoneColor.offline)
                .frame(width: SitBreakSpace.sm, height: SitBreakSpace.sm)
                .opacity(presence == .searching && dimmed ? SitBreakLayout.dimmed : 1)
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(PhoneColor.ink)
                .lineLimit(1)
        }
        .frame(width: PhoneMetrics.chipWidth, height: PhoneMetrics.chipHeight)
        .background(PhoneColor.surface, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(presence == .online ? "Linked" : presence.title)
        .onAppear { dimmed = presence == .searching }
        .onChange(of: presence) { _, next in
            dimmed = next == .searching
        }
        .animation(
            presence == .searching ? .easeInOut(duration: SitBreakLayout.pulse).repeatForever(autoreverses: true) : .default,
            value: dimmed
        )
    }

    private var title: String {
        switch presence {
        case .online: "Linked"
        case .searching: "Looking"
        default: "Offline"
        }
    }
}
