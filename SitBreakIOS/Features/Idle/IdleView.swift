import SitBreakCore
import SwiftUI

struct IdleView: View {
    var session: BreakSessionModel
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSettings = false
    @State private var motion = MotionAccess()
    @State private var notifications = NotificationAccess()

    var body: some View {
        PhoneSessionScreen(
            title: session.microphoneInUse ? "On hold" : "Sitting",
            presence: presence,
            progress: ringProgress,
            value: clock,
            ticker: remainingSeconds.map(Double.init),
            caption: caption,
            valueSize: 64,
            panelTitle: panelTitle,
            panelSubtitle: panelSubtitle,
            warning: warning,
            buttonTitle: "Start Break",
            buttonFilled: session.isConnected,
            buttonEnabled: session.canStartBreak && !session.microphoneInUse,
            buttonAction: { session.startBreak() },
            footer: "Settings",
            footerAction: { showSettings = true }
        ) {
            EmptyView()
        }
        .sheet(isPresented: $showSettings) {
            PostureSettingsSheet(session: session)
        }
        .onAppear {
            motion.refresh()
            notifications.refresh()
            session.onIdleAppear()
        }
        .onDisappear { session.onIdleDisappear() }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            motion.refresh()
            notifications.refresh()
        }
    }

    private var presence: MacPresence {
        MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel)
    }

    private var remainingSeconds: Int? {
        PhoneClock.seconds(from: session.countdownText)
    }

    private var clock: String {
        if session.countdownText.contains(":") { return session.countdownText }
        return "--:--"
    }

    private var ringProgress: Double {
        guard let remaining = remainingSeconds else { return 0 }
        let total = max(1, session.settings.sitDurationMinutes * 60)
        return min(1, max(0, Double(remaining) / Double(total)))
    }

    private var livePairingNotice: String? {
        CompanionPairingCopy.visibleNotice(session.pairingMessage)
    }

    private var caption: String {
        if let livePairingNotice { return livePairingNotice }
        if session.microphoneInUse { return "Paused" }
        if session.macStatus?.hasPrefix("Paused") == true { return "Paused" }
        if let remaining = remainingSeconds { return PhoneClock.breakAt(remaining: remaining) }
        if session.isConnected { return "Not sitting yet" }
        switch presence {
        case .bluetoothOff: return "Bluetooth is off"
        case .bluetoothDenied: return "Bluetooth is blocked"
        case .searching: return "Looking for your Mac"
        case .unpaired: return CompanionPairingCopy.unpaired
        case .needsUpdate: return CompanionPairingCopy.updateAll
        case .online, .offline: return "Waiting for your Mac"
        }
    }

    private var panelTitle: String {
        if let livePairingNotice { return livePairingNotice }
        if session.microphoneInUse { return "Microphone in use" }
        if session.isConnected || remainingSeconds != nil { return "Next break" }
        switch presence {
        case .bluetoothOff: return "Bluetooth is off"
        case .bluetoothDenied: return "Bluetooth is blocked"
        case .searching: return "Looking for your Mac"
        case .unpaired: return CompanionPairingCopy.unpaired
        case .needsUpdate: return CompanionPairingCopy.updateAll
        case .online, .offline: return "Mac disconnected"
        }
    }

    private var panelSubtitle: String {
        if livePairingNotice != nil { return "The number must match your Mac." }
        if session.microphoneInUse { return "Resumes when the mic is free." }
        if session.isConnected || remainingSeconds != nil {
            return "Steps to unlock: \(session.settings.stepTarget)"
        }
        switch presence {
        case .bluetoothOff: return "Turn it on to reach your Mac."
        case .bluetoothDenied: return "Allow Bluetooth in Settings."
        case .searching: return "Keep your iPhone nearby."
        case .unpaired: return "Choose Pair a device on the Mac."
        case .needsUpdate: return "Install the same version on Mac, iPhone, and Watch."
        case .online, .offline: return "Steps still counting."
        }
    }

    private var warning: String? {
        var lines: [String] = []
        if motion.status == .denied || motion.status == .restricted {
            lines.append("Motion is blocked. Steps will not count.")
        }
        if notifications.status == .denied {
            lines.append("Notifications are off.")
        }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }
}
