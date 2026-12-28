import SitBreakCore
import SwiftUI

struct UnlockingView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: SitBreakSpace.md) {
            if session.needsRetry || !session.isConnected {
                Text("\(session.steps) steps done")
                    .font(.title2.weight(.medium).monospacedDigit())
                    .foregroundStyle(SitBreakStyle.ink)
                Text("Walk near your Mac")
                    .font(.subheadline)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
                if session.needsRetry {
                    PrimaryBreakButton(title: "Send Unlock") {
                        session.retryUnlock()
                    }
                    .padding(.top, SitBreakSpace.md)
                }
            } else {
                VStack(spacing: SitBreakSpace.lg) {
                    ProgressView()
                        .controlSize(.large)
                        .tint(SitBreakStyle.cobalt)
                    Text("Unlocking Mac")
                        .font(.subheadline)
                        .foregroundStyle(SitBreakStyle.secondaryInk)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
