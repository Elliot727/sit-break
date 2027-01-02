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
        pedometer.queryPedometerData(
            from: end.addingTimeInterval(-60),
            to: end,
            withHandler: Self.motionQueryHandler { [weak self] status in
                Task { @MainActor in
                    self?.status = status
                }
            }
        )
    }

    nonisolated private static func motionQueryHandler(
        onStatus: @escaping @Sendable (CMAuthorizationStatus) -> Void
    ) -> CMPedometerHandler {
        { _, _ in
            onStatus(CMPedometer.authorizationStatus())
        }
    }
}

/// Asks for alert permission. A scheduled stand alert shows even when Take a Lap is closed.
@MainActor
@Observable
final class NotificationAccess {
    private(set) var status: UNAuthorizationStatus = .notDetermined

    func refresh() {
        UNUserNotificationCenter.current().getNotificationSettings(
            completionHandler: Self.settingsHandler { [weak self] status in
                Task { @MainActor in
                    self?.status = status
                }
            }
        )
    }

    nonisolated private static func settingsHandler(
        onStatus: @escaping @Sendable (UNAuthorizationStatus) -> Void
    ) -> (UNNotificationSettings) -> Void {
        { settings in
            onStatus(settings.authorizationStatus)
        }
    }

    func request() {
        IOSBreakNotifier().requestPermission { [weak self] in
            self?.refresh()
        }
    }
}
