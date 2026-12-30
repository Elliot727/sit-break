import SwiftUI

struct HandshakeStepView: View {
    var session: BreakSessionModel
    var minutes: Int
    var onFinish: () -> Void

    var body: some View {
        OnboardingPage(
            title: "Open the app\non your Mac",
            unit: unit,
            hint: "The two will find each other.",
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
            session.setSitMinutes(minutes)
            session.onIdleAppear()
        }
    }

    private var unit: String {
        let presence = MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
        switch presence {
        case .online: return "Mac linked"
        case .bluetoothOff: return "Bluetooth is off"
        case .bluetoothDenied: return "Bluetooth is blocked"
        case .searching, .offline: return "Looking for your Mac"
        }
    }
}
