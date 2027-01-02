import SitBreakCore
import SwiftUI

struct UnlockingView: View {
    var session: BreakSessionModel

    var body: some View {
        WatchSessionScreen(
            presence: presence,
            value: "\(session.steps)",
            ticker: Double(session.steps),
            caption: "steps walked",
            buttonTitle: session.needsRetry ? "Send Unlock" : nil,
            buttonAction: { session.retryUnlock() }
        ) {
            if waiting {
                Text(waitingDetail)
                    .font(.system(size: SitBreakType.caption, weight: .medium))
                    .foregroundStyle(WatchColor.secondary)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(SitBreakLayout.minScale)
            } else {
                ProgressView()
                    .tint(WatchColor.type)
            }
        }
    }

    private var presence: MacPresence {
        MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
    }

    private var waiting: Bool {
        session.needsRetry || !session.isConnected
    }

    private var waitingDetail: String {
        switch presence {
        case .bluetoothOff: "Bluetooth is off"
        case .bluetoothDenied: "Bluetooth is blocked"
        case .offline: "Mac disconnected"
        case .unpaired: CompanionPairingCopy.unpaired
        case .needsUpdate: CompanionPairingCopy.updateAll
        case .online, .searching: "Walk near your Mac"
        }
    }
}
