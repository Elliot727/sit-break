import SitBreakCore
import SwiftUI

struct APTResetView: View {
    var session: BreakSessionModel

    var body: some View {
        WatchSessionScreen(
            presence: presence,
            value: "\(session.aptSecondsRemaining)",
            ticker: Double(session.aptSecondsRemaining),
            caption: "seconds",
            buttonTitle: session.postureAwaitingStart ? "Start" : nil,
            isPrimaryAction: WatchPrimaryActionPolicy.isPrimary(.startPosture, for: session.watchPrimaryAction),
            buttonAction: { session.beginAPT() },
            skipTitle: "Skip",
            skipAction: { session.skipPosture() }
        ) {
            VStack(spacing: 0) {
                Text(cueTitle)
                Text(cueSubtitle)
            }
            .font(.system(size: SitBreakType.caption, weight: .medium))
            .foregroundStyle(WatchColor.secondary)
            .multilineTextAlignment(.center)
        }
    }

    private var presence: MacPresence {
        MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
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
