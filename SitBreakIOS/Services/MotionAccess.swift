import CoreMotion
import Foundation
import Observation
import UserNotifications

/// Asks for Motion permission and keeps the result. The prompt appears on the first pedometer query.
@MainActor
@Observable
final class MotionAccess {
    private let pedometer = CMPedometer()
    private(set) var status: CMAuthorizationStatus = CMPedometer.authorizationStatus()

    func refresh() {
        status = CMPedometer.authorizationStatus()
    }

    func request() {
        guard CMPedometer.isStepCountingAvailable() else {
            status = .restricted
            return
        }
        let end = Date()
        pedometer.queryPedometerData(from: end.addingTimeInterval(-60), to: end) { [weak self] _, _ in
            let status = CMPedometer.authorizationStatus()
            Task { @MainActor in
                self?.status = status
            }
        }
    }
}

/// Asks for alert permission. A scheduled stand alert shows even when Sit Break is closed.
@MainActor
@Observable
final class NotificationAccess {
    private(set) var status: UNAuthorizationStatus = .notDetermined

    func refresh() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let status = settings.authorizationStatus
            Task { @MainActor in
                self?.status = status
            }
        }
    }

    func request() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { [weak self] _, _ in
            Task { @MainActor in
                self?.refresh()
            }
        }
    }
}
