import SwiftUI

struct IdleView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: 0) {
            ConnectionStatus(
                presence: MacPresence(
                    isConnected: session.isConnected,
                    connectionLabel: session.connectionLabel
                )
            )
            .frame(maxWidth: .infinity)
            .padding(.top, 2)

            Spacer(minLength: 0)

            Text(session.todayLine)
                .font(.system(size: 17, weight: .medium).monospacedDigit())
                .foregroundStyle(SitBreakStyle.ink)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .lineLimit(2)

            Spacer(minLength: 0)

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
