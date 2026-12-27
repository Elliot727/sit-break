import SwiftUI

struct APTResetView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Text("\(session.aptSecondsRemaining)")
                .font(.system(size: 76, weight: .regular).monospacedDigit())
                .foregroundStyle(SitBreakStyle.ink)
            Text(session.currentCue)
                .font(.body)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.center)
                .padding(.top, 8)
                .padding(.horizontal, 12)
            Spacer(minLength: 0)
            Button("Skip") {
                session.skipPosture()
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(SitBreakStyle.cobalt)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .padding(.bottom, 8)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
