import SitBreakCore
import SwiftUI

struct APTResetView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: SitBreakSpace.none) {
            Spacer(minLength: SitBreakSpace.none)
            Text("\(session.aptSecondsRemaining)")
                .font(SitBreakFont.phoneHero)
                .foregroundStyle(SitBreakStyle.ink)
            Text(session.currentCue)
                .font(.body)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.center)
                .padding(.top, SitBreakSpace.m)
                .padding(.horizontal, SitBreakSpace.l)
            Spacer(minLength: SitBreakSpace.none)
            Button("Skip") {
                session.skipPosture()
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, SitBreakSpace.menuPad)
            .buttonStyle(.bordered)
            .buttonBorderShape(.roundedRectangle(radius: SitBreakRadius.control))
            .tint(SitBreakStyle.cobalt)
            .padding(.bottom, SitBreakSpace.sm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
