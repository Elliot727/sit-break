import SwiftUI

struct APTResetView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: 4) {
            Text("\(session.aptSecondsRemaining)")
                .font(.system(size: 46, weight: .medium).monospacedDigit())
                .foregroundStyle(SitBreakStyle.ink)
            Text(session.currentCue)
                .font(.system(size: 12))
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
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
