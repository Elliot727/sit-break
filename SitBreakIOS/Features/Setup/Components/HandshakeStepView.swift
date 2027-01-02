import SitBreakCore
import SwiftUI

struct HandshakeStepView: View {
    var session: BreakSessionModel
    var onFinish: () -> Void

    var body: some View {
        OnboardingPage(
            title: "Open the app\non your Mac",
            unit: unit,
            hint: "Choose Pair a device on the Mac. This iPhone connects on its own.",
            buttonTitle: "Done",
            hero: {
                HandshakeMark(linked: session.isConnected)
            },
            middle: {
                OnboardingPill(text: "Keep your iPhone nearby")
            },
            action: onFinish
        )
        .onAppear {
            session.onIdleAppear()
        }
    }

    private var unit: String {
        let presence = MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
        switch presence {
        case .online: return "Mac linked"
        case .bluetoothOff: return "Bluetooth is off"
        case .bluetoothDenied: return "Bluetooth is blocked"
        case .unpaired: return CompanionPairingCopy.unpaired
        case .needsUpdate: return CompanionPairingCopy.updateAll
        case .searching, .offline: return "Looking for your Mac"
        }
    }
}
