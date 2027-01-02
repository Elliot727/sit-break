import SitBreakCore
import SwiftUI

struct WalkingView: View {
    var session: BreakSessionModel

    var body: some View {
        PhoneSessionScreen(
            title: "Walking",
            presence: presence,
            progress: session.stepProgress,
            value: "\(session.steps)",
            ticker: Double(session.steps),
            caption: "of \(session.settings.stepTarget) steps",
            handoff: WalkHandoffPresentation.phoneBreak(session.walkOwner),
            valueSize: 72,
            panelTitle: "Keep walking",
            panelSubtitle: panelSubtitle
        ) {
            AddStepsButton(session: session)
        }
    }

    private var presence: MacPresence {
        MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
    }

    private var panelSubtitle: String {
        let remaining = max(0, session.settings.stepTarget - session.steps)
        switch presence {
        case .online, .searching:
            return "Steps to go: \(remaining)"
        case .bluetoothOff:
            return "Bluetooth is off. Still counting."
        case .bluetoothDenied:
            return "Bluetooth is blocked. Still counting."
        case .offline:
            return "Mac disconnected. Still counting."
        case .unpaired:
            return CompanionPairingCopy.unpaired
        case .needsUpdate:
            return CompanionPairingCopy.updateAll
        }
    }
}
