import CoreBluetooth
import SwiftUI

struct PermissionsStepView: View {
    var session: BreakSessionModel
    var onContinue: () -> Void
    @Environment(\.scenePhase) private var scenePhase
    @State private var motion = MotionAccess()
    @State private var notifications = NotificationAccess()

    var body: some View {
        OnboardingPage(
            title: "Before we\nstart",
            unit: "quick permissions",
            hint: "To find your Mac, count steps, and tell you when to stand.",
            buttonTitle: "Continue",
            hero: {
                HeroNumber(text: "3")
                    .font(.system(size: 150, weight: .bold))
            },
            middle: {
                OnboardingPill(text: "Bluetooth  ·  Motion  ·  Alerts")
            },
            action: continuePermissions
        )
        .onAppear {
            motion.refresh()
            notifications.refresh()
            if CBManager.authorization != .notDetermined {
                session.onIdleAppear()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            motion.refresh()
            notifications.refresh()
        }
    }

    private func continuePermissions() {
        if CBManager.authorization == .notDetermined {
            session.onIdleAppear()
            return
        }
        if motion.status == .notDetermined {
            motion.request()
            return
        }
        if notifications.status == .notDetermined {
            notifications.request()
            return
        }
        session.onIdleAppear()
        onContinue()
    }
}
