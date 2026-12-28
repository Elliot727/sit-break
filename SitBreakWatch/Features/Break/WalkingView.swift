import SwiftUI

struct WalkingView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: 2) {
            StepRing(
                progress: session.stepProgress,
                steps: session.steps,
                target: session.settings.stepTarget
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            if let note = walkNote {
                Text(note)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(SitBreakStyle.secondaryInk)
            }
#if targetEnvironment(simulator)
            Button("Add 10 steps") {
                session.debugAddSteps()
            }
            .font(.system(size: 10))
            .foregroundStyle(SitBreakStyle.secondaryInk)
#endif
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var walkNote: String? {
        switch MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel) {
        case .offline: "Out of range"
        case .bluetoothOff: "Bluetooth off"
        case .bluetoothDenied: "Bluetooth blocked"
        case .online, .searching: nil
        }
    }
}
