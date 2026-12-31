import SitBreakCore
import SwiftUI

enum MacPresence: Equatable {
    case online
    case searching
    case offline
    case bluetoothOff
    case bluetoothDenied

    init(isConnected: Bool, connectionLabel: String) {
        if isConnected {
            self = .online
            return
        }
        switch connectionLabel {
        case "Looking for Mac…", "Connecting…", "Mac idle":
            self = .searching
        case "Bluetooth off":
            self = .bluetoothOff
        case "Bluetooth access denied":
            self = .bluetoothDenied
        default:
            self = .offline
        }
    }

    /// A new walk cannot reach the Mac while the radio is off or blocked.
    var blocksNewBreak: Bool {
        switch self {
        case .bluetoothOff, .bluetoothDenied: true
        case .online, .searching, .offline: false
        }
    }
}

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
