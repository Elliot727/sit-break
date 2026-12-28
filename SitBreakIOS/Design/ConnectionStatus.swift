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

    var title: String {
        switch self {
        case .online: "Mac"
        case .searching: "Searching"
        case .offline: "Offline"
        case .bluetoothOff: "Bluetooth off"
        case .bluetoothDenied: "Bluetooth blocked"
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

struct PhoneHeader: View {
    var presence: MacPresence
    var showsSettings = false
    var onSettings: () -> Void = {}

    var body: some View {
        HStack {
            ConnectionStatus(presence: presence)
            Spacer()
            if showsSettings {
                Button(action: onSettings) {
                    Image(systemName: "gearshape")
                        .font(.body)
                        .foregroundStyle(SitBreakStyle.secondaryInk)
                        .frame(width: SitBreakLayout.hit, height: SitBreakLayout.hit)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }
        }
    }
}

struct ConnectionStatus: View {
    var presence: MacPresence
    @State private var dimmed = false

    var body: some View {
        HStack(spacing: SitBreakSpace.sm) {
            marker
            Text(presence.title)
                .font(.subheadline)
                .foregroundStyle(SitBreakStyle.secondaryInk)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(presence.title)
        .onAppear { dimmed = presence == .searching }
        .onChange(of: presence) { _, next in
            dimmed = next == .searching
        }
    }

    @ViewBuilder
    private var marker: some View {
        switch presence {
        case .online:
            Circle()
                .fill(SitBreakStyle.unlocked)
                .frame(width: SitBreakSpace.xs, height: SitBreakSpace.xs)
        case .searching:
            Circle()
                .fill(SitBreakStyle.secondaryInk)
                .frame(width: SitBreakSpace.xs, height: SitBreakSpace.xs)
                .opacity(dimmed ? SitBreakLayout.dimmed : 1)
                .animation(.easeInOut(duration: SitBreakLayout.pulse).repeatForever(autoreverses: true), value: dimmed)
        case .offline, .bluetoothOff, .bluetoothDenied:
            Circle()
                .stroke(SitBreakStyle.secondaryInk, lineWidth: SitBreakSpace.hairline)
                .frame(width: SitBreakSpace.xs, height: SitBreakSpace.xs)
        }
    }
}
