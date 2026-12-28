import SitBreakCore
import SwiftUI

struct WalkingView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: 0) {
            StepRing(
                progress: session.stepProgress,
                steps: session.steps,
                target: session.settings.stepTarget
            )
            .padding(.horizontal, SitBreakSpace.xxl)
            .frame(maxWidth: SitBreakLayout.phoneRing)
            Text(statusLine)
                .font(.subheadline)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.center)
                .padding(.top, SitBreakSpace.xl)
#if targetEnvironment(simulator)
            Button("Add 10 steps") {
                session.debugAddSteps()
            }
            .font(.caption)
            .foregroundStyle(SitBreakStyle.secondaryInk)
            .padding(.top, SitBreakSpace.md)
#endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var statusLine: String {
        let presence = MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
        switch presence {
        case .bluetoothOff: return "Bluetooth is off. Still counting."
        case .bluetoothDenied: return "Bluetooth is blocked. Still counting."
        case .offline: return "Mac disconnected. Still counting."
        case .online, .searching: return "Walk to unlock"
        }
    }
}
