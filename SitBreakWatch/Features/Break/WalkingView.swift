import SitBreakCore
import SwiftUI

struct WalkingView: View {
    var session: BreakSessionModel

    var body: some View {
        WatchSessionScreen(
            presence: presence,
            value: "\(session.steps)",
            ticker: Double(session.steps),
            caption: "of \(session.settings.stepTarget) steps"
        ) {
            VStack(spacing: SitBreakSpace.xs) {
                if let note = walkNote {
                    Text(note)
                        .font(.system(size: SitBreakType.caption, weight: .medium))
                        .foregroundStyle(WatchColor.secondary)
                        .multilineTextAlignment(.center)
                }
#if targetEnvironment(simulator)
                Button("Add 10 steps") {
                    session.debugAddSteps()
                }
                .buttonStyle(.plain)
                .font(.system(size: SitBreakType.caption))
                .foregroundStyle(WatchColor.secondary)
#endif
            }
        }
    }

    private var presence: MacPresence {
        MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
    }

    private var walkNote: String? {
        switch presence {
        case .offline: "Out of range"
        case .bluetoothOff: "Bluetooth off"
        case .bluetoothDenied: "Bluetooth blocked"
        case .unpaired: CompanionPairingCopy.unpaired
        case .needsUpdate: CompanionPairingCopy.updateAll
        case .online, .searching: nil
        }
    }
}
