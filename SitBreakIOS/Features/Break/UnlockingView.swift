import SitBreakCore
import SwiftUI

struct UnlockingView: View {
    var session: BreakSessionModel

    var body: some View {
        PhoneSessionScreen(
            title: "Unlocking",
            presence: presence,
            progress: 1,
            value: "\(session.steps)",
            ticker: Double(session.steps),
            caption: "steps walked",
            valueSize: 72,
            panelTitle: waiting ? "Walk back to your Mac to unlock" : "Unlocking Mac",
            panelSubtitle: waiting ? waitingDetail : "Sending to your Mac",
            buttonTitle: session.needsRetry ? "Send Unlock" : nil,
            buttonAction: { session.retryUnlock() }
        ) {
            if !waiting {
                UnlockingSpinner()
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
        case .bluetoothOff: "Bluetooth is off. Still counting."
        case .bluetoothDenied: "Bluetooth is blocked. Still counting."
        case .offline: "The unlock will send when you’re close."
        case .unpaired: CompanionPairingCopy.unpaired
        case .needsUpdate: CompanionPairingCopy.updateAll
        case .online, .searching: "The unlock will send when you’re close."
        }
    }
}
