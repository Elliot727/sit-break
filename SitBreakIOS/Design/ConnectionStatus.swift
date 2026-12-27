import SwiftUI

enum MacPresence: Equatable {
    case online
    case searching
    case offline

    init(isConnected: Bool, connectionLabel: String) {
        if isConnected {
            self = .online
            return
        }
        switch connectionLabel {
        case "Looking for Mac…", "Connecting…", "Mac idle":
            self = .searching
        default:
            self = .offline
        }
    }

    var title: String {
        switch self {
        case .online: "Mac"
        case .searching: "Searching"
        case .offline: "Offline"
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
                        .frame(width: 44, height: 44)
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
        HStack(spacing: 7) {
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
                .frame(width: 6, height: 6)
        case .searching:
            Circle()
                .fill(SitBreakStyle.secondaryInk)
                .frame(width: 6, height: 6)
                .opacity(dimmed ? 0.2 : 1)
                .animation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true), value: dimmed)
        case .offline:
            Circle()
                .stroke(SitBreakStyle.secondaryInk, lineWidth: 1)
                .frame(width: 6, height: 6)
        }
    }
}
