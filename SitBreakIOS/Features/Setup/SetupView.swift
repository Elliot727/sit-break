import CoreBluetooth
import SitBreakCore
import SwiftUI
import UserNotifications

/// First launch. One permission at a time, then a plain line for whether the Mac is linked.
struct SetupView: View {
    var session: BreakSessionModel
    var onFinish: () -> Void
    @State private var motion = MotionAccess()
    @State private var notifications = NotificationAccess()

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.huge) {
            VStack(alignment: .leading, spacing: SitBreakSpace.sm) {
                Text("Link your Mac")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(SitBreakStyle.ink)
                Text("Allow Bluetooth, Motion, and Notifications. The stand alert still shows if Sit Break is closed.")
                    .font(.body)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: SitBreakSpace.xl) {
                SetupRow(title: "Bluetooth", detail: bluetoothDetail)
                SetupRow(title: "Motion", detail: motionDetail)
                SetupRow(title: "Notifications", detail: notificationDetail)
                SetupRow(title: "Mac", detail: macDetail)
            }

            Spacer(minLength: SitBreakSpace.none)

            PrimaryBreakButton(title: actionTitle) {
                performAction()
            }
        }
        .padding(.horizontal, SitBreakSpace.screen)
        .padding(.top, SitBreakSpace.setupTop)
        .padding(.bottom, SitBreakSpace.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(SitBreakStyle.canvas.ignoresSafeArea())
        .onAppear {
            motion.refresh()
            notifications.refresh()
            if CBManager.authorization != .notDetermined {
                session.onIdleAppear()
            }
        }
    }

    private var bluetoothDecided: Bool {
        CBManager.authorization != .notDetermined
    }

    private var motionDecided: Bool {
        motion.status != .notDetermined
    }

    private var notificationsDecided: Bool {
        notifications.status != .notDetermined
    }

    private var actionTitle: String {
        if !bluetoothDecided { return "Allow Bluetooth" }
        if !motionDecided { return "Allow Motion" }
        if !notificationsDecided { return "Allow Notifications" }
        return "Continue"
    }

    private func performAction() {
        if !bluetoothDecided {
            session.onIdleAppear()
            return
        }
        if !motionDecided {
            motion.request()
            return
        }
        if !notificationsDecided {
            notifications.request()
            return
        }
        onFinish()
    }

    private var bluetoothDetail: String {
        switch CBManager.authorization {
        case .notDetermined:
            return "Not asked yet"
        case .denied, .restricted:
            return "Blocked"
        case .allowedAlways:
            return session.connectionLabel == "Bluetooth off" ? "Off" : "On"
        @unknown default:
            return "Unavailable"
        }
    }

    private var motionDetail: String {
        switch motion.status {
        case .notDetermined: "Not asked yet"
        case .denied, .restricted: "Blocked"
        case .authorized: "On"
        @unknown default: "Unavailable"
        }
    }

    private var notificationDetail: String {
        switch notifications.status {
        case .notDetermined: "Not asked yet"
        case .denied: "Blocked"
        case .authorized, .provisional, .ephemeral: "On"
        @unknown default: "Unavailable"
        }
    }

    private var macDetail: String {
        if session.isConnected { return "Linked" }
        switch session.connectionLabel {
        case "Bluetooth off": return "Bluetooth is off"
        case "Bluetooth access denied": return "Bluetooth is blocked"
        case "Looking for Mac…", "Connecting…": return "Looking…"
        default: return "Not linked"
        }
    }
}

private struct SetupRow: View {
    var title: String
    var detail: String

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.body)
                .foregroundStyle(SitBreakStyle.ink)
            Spacer(minLength: SitBreakSpace.l)
            Text(detail)
                .font(.body)
                .foregroundStyle(detail == "Linked" || detail == "On" ? SitBreakStyle.unlocked : SitBreakStyle.secondaryInk)
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
