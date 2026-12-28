import SitBreakCore
import SwiftUI

struct BreakView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: SitBreakSpace.none) {
            PhoneHeader(
                presence: MacPresence(
                    isConnected: session.isConnected,
                    connectionLabel: session.connectionLabel
                )
            )
            switch session.phase {
            case .idle:
                EmptyView()
            case .walking:
                WalkingView(session: session)
            case .aptReset:
                APTResetView(session: session)
            case .sending:
                UnlockingView(session: session)
            case .complete:
                BreakCompleteView(session: session)
            }
        }
        .padding(.horizontal, SitBreakSpace.screen)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SitBreakStyle.canvas.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: session.successHapticTick)
    }
}
