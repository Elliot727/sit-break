import SitBreakCore
import SwiftUI

struct APTResetView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: SitBreakSpace.xs) {
            Text("\(session.aptSecondsRemaining)")
                .font(SitBreakFont.countdown)
                .foregroundStyle(SitBreakStyle.ink)
            Text(session.currentCue)
                .font(SitBreakFont.cue)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(SitBreakLayout.minScalePosture)
            Button("Skip") {
                session.skipPosture()
            }
            .buttonStyle(.plain)
            .font(.body.weight(.semibold))
            .foregroundStyle(SitBreakStyle.cobalt)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
