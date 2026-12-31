import SitBreakCore
import SwiftUI

struct BreakCompleteView: View {
    var session: BreakSessionModel

    var body: some View {
        WatchSessionScreen(
            presence: presence,
            value: "\(session.steps)",
            ticker: Double(session.steps),
            caption: "steps walked",
            buttonTitle: "Done",
            buttonAction: { session.finishAndSleep() }
        ) {
            Text("Next break in: \(session.settings.sitDurationMinutes)m")
                .font(.system(size: SitBreakType.caption, weight: .medium))
                .foregroundStyle(WatchColor.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var presence: MacPresence {
        MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
    }
}
