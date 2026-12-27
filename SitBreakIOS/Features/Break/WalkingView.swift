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
            .padding(.horizontal, 28)
            .frame(maxWidth: 340)
#if targetEnvironment(simulator)
            Button("Add 10 steps") {
                session.debugAddSteps()
            }
            .font(.caption)
            .foregroundStyle(SitBreakStyle.secondaryInk)
            .padding(.top, 12)
#endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
