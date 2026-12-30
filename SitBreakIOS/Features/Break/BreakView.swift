import SitBreakCore
import SwiftUI

struct BreakView: View {
    var session: BreakSessionModel

    var body: some View {
        Group {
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
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PhoneColor.canvas.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.success, trigger: session.successHapticTick)
    }
}
