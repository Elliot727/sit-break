import SwiftUI

struct UnlockingView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: 6) {
            if session.needsRetry || !session.isConnected {
                Text("\(session.steps) steps done · walk near Mac")
                    .font(.system(size: 13, weight: .medium).monospacedDigit())
                    .foregroundStyle(SitBreakStyle.ink)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                if session.needsRetry {
                    PrimaryBreakButton(title: "Unlock") {
                        session.retryUnlock()
                    }
                }
            } else {
                ProgressView()
                    .tint(SitBreakStyle.cobalt)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
