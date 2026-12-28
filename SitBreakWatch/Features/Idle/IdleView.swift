import SitBreakCore
import SwiftUI

struct IdleView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: SitBreakSpace.none) {
            ConnectionStatus(
                presence: MacPresence(
                    isConnected: session.isConnected,
                    connectionLabel: session.connectionLabel
                )
            )
            .frame(maxWidth: .infinity)
            .padding(.top, SitBreakSpace.xxs)

            Spacer(minLength: SitBreakSpace.none)

            Text(session.todayLine)
                .font(SitBreakFont.tally)
                .foregroundStyle(SitBreakStyle.ink)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(SitBreakLayout.minScaleWatch)
                .lineLimit(2)

            Spacer(minLength: SitBreakSpace.none)

            PrimaryBreakButton(title: "Start Break") {
                session.startBreak()
            }
            .disabled(!session.canStartBreak)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { session.onIdleAppear() }
        .onDisappear { session.onIdleDisappear() }
    }
}
