import SitBreakCore
import SwiftUI

struct APTResetView: View {
    var session: BreakSessionModel

    var body: some View {
        PhoneSessionScreen(
            title: "Posture reset",
            presence: presence,
            progress: progress,
            value: "\(session.aptSecondsRemaining)",
            ticker: Double(session.aptSecondsRemaining),
            caption: "seconds",
            valueSize: 72,
            panelTitle: cueTitle,
            panelSubtitle: cueSubtitle,
            buttonTitle: "Skip",
            buttonAction: { session.skipPosture() }
        ) {
            EmptyView()
        }
    }

    private var presence: MacPresence {
        MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
    }

    private var progress: Double {
        let duration = max(1, session.settings.aptResetDuration)
        return min(1, Double(session.aptSecondsRemaining) / duration)
    }

    private var firstCue: Bool {
        session.cueIndex % session.cues.count == 0
    }

    private var cueTitle: String {
        firstCue ? "Stand tall." : "Hip-flexor stretch."
    }

    private var cueSubtitle: String {
        firstCue ? "Next: hip-flexor stretch" : "Next: stand tall"
    }
}
