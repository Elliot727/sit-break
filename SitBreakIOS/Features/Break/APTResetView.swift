import SitBreakCore
import SwiftUI

struct APTResetView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Text("\(session.aptSecondsRemaining)")
                .font(SitBreakFont.phoneHero)
                .foregroundStyle(SitBreakStyle.ink)
            Text(session.currentCue)
                .font(.body)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.center)
                .padding(.top, SitBreakSpace.md)
                .padding(.horizontal, SitBreakSpace.md)
            Spacer(minLength: 0)
            Button("Skip") {
                session.skipPosture()
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, SitBreakSpace.lg)
            .buttonStyle(.bordered)
            .buttonBorderShape(.roundedRectangle(radius: SitBreakRadius.md))
            .tint(SitBreakStyle.cobalt)
            .padding(.bottom, SitBreakSpace.sm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
