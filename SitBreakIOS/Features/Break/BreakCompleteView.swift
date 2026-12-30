import SitBreakCore
import SwiftUI

struct BreakCompleteView: View {
    var session: BreakSessionModel

    var body: some View {
        PhoneSessionScreen(
            title: "Done",
            presence: presence,
            progress: 1,
            value: "\(session.steps)",
            ticker: Double(session.steps),
            caption: "steps walked",
            valueSize: 72,
            panelTitle: "Break complete.",
            panelSubtitle: "Next break in: \(session.settings.sitDurationMinutes)m",
            buttonTitle: "Done",
            buttonAction: { session.finishAndSleep() }
        ) {
            EmptyView()
        }
    }

    private var presence: MacPresence {
        MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
    }
}
