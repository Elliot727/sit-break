import SitBreakCore
import SwiftUI

struct IdleView: View {
    var session: BreakSessionModel

    var body: some View {
        WatchSessionScreen(
            presence: presence,
            value: clock,
            ticker: remainingSeconds.map(Double.init),
            caption: caption,
            buttonTitle: "Start Break",
            buttonEnabled: session.canStartBreak && !session.microphoneInUse,
            isPrimaryAction: WatchPrimaryActionPolicy.isPrimary(.startBreak, for: primaryAction),
            buttonAction: { session.startBreak() }
        ) {
            EmptyView()
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { session.onIdleAppear() }
        .onDisappear { session.onIdleDisappear() }
    }

    private var primaryAction: WatchPrimaryAction? {
        WatchPrimaryActionPolicy.resolve(
            phase: session.phase,
            canStartBreak: session.canStartBreak,
            microphoneInUse: session.microphoneInUse,
            postureAwaitingStart: session.postureAwaitingStart
        )
    }

    private var presence: MacPresence {
        MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
    }

    private var remainingSeconds: Int? {
        WatchClock.seconds(from: session.countdownText)
    }

    private var clock: String {
        if session.countdownText.contains(":") { return session.countdownText }
        return "--:--"
    }

    private var caption: String {
        if session.microphoneInUse || session.macStatus?.hasPrefix("Paused") == true { return "Paused" }
        if remainingSeconds != nil { return WatchClock.breakAt(remaining: remainingSeconds ?? 0) }
        if session.isConnected { return "Not sitting yet" }
        switch presence {
        case .bluetoothOff: return "Bluetooth is off"
        case .bluetoothDenied: return "Bluetooth is blocked"
        case .searching: return "Looking for your Mac"
        case .online, .offline: return "Waiting for your Mac"
        }
    }
}
