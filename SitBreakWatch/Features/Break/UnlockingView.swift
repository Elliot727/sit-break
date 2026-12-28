import SitBreakCore
import SwiftUI

struct UnlockingView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: SitBreakSpace.s) {
            if session.needsRetry || !session.isConnected {
                Text("\(session.steps) steps done · walk near Mac")
                    .font(SitBreakFont.unlock)
                    .foregroundStyle(SitBreakStyle.ink)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(SitBreakLayout.minScaleWatch)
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
