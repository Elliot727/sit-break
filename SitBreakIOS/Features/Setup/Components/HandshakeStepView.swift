import SitBreakCore
import SwiftUI

struct HandshakeStepView: View {
    var session: BreakSessionModel
    var onFinish: () -> Void

    var body: some View {
        OnboardingPage(
            title: title,
            unit: unit,
            hint: hint,
            buttonTitle: "Done",
            hero: {
                HandshakeMark(linked: session.isConnected || session.pairingMessage == CompanionPairingCopy.paired)
            },
            middle: {
                OnboardingPill(text: checkCode == nil ? "Keep your iPhone nearby" : "It must match the Mac")
            },
            action: onFinish
        )
        .onAppear {
            session.onIdleAppear()
            finishIfPaired()
        }
        .onChange(of: session.pairingMessage) { _, _ in
            finishIfPaired()
        }
    }

    private var checkCode: String? {
        let prefix = "Check your Mac shows "
        guard session.pairingMessage.hasPrefix(prefix) else { return nil }
        return String(session.pairingMessage.dropFirst(prefix.count))
    }

    private var title: String {
        checkCode ?? "Open the app\non your Mac"
    }

    private var hint: String {
        if checkCode != nil {
            return "Stay on this screen until the Mac allows this iPhone."
        }
        return "Choose Pair a device on the Mac. This iPhone connects on its own."
    }

    private func finishIfPaired() {
        guard session.pairingMessage == CompanionPairingCopy.paired else { return }
        onFinish()
    }

    private var unit: String {
        if checkCode != nil {
            return "Check your Mac shows this"
        }
        if let notice = CompanionPairingCopy.visibleNotice(session.pairingMessage) {
            return notice
        }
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
