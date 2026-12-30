import Foundation
import SitBreakCore
import UserNotifications

@MainActor
final class IOSBreakNotifier: BreakNotifying {
    static let categoryIdentifier = "sitbreak.breakStarted"
    static let startBreakAction = "sitbreak.startBreak"
    static let openWatchAction = "sitbreak.openWatch"
    static let requestIdentifier = "sitbreak.ios.break-started"
    static let dueIdentifier = "sitbreak.ios.break-due"
    private static let dueKey = "sitbreak.ios.alertDue"
    private static let stepsKey = "sitbreak.ios.alertSteps"

    func requestPermission() {
        requestPermission(completion: nil)
    }

    func requestPermission(completion: (@MainActor @Sendable () -> Void)?) {
        registerCategory()
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
            Task { @MainActor in
                completion?()
            }
        }
    }

    /// Puts a future stand alert back on the system queue.
    /// A due time that already passed returns now, so the caller can suppress a second banner.
    /// The scheduled notification is what fires. Posting again here stacks a duplicate.
    func rearmStoredAlert() -> Date? {
        let defaults = UserDefaults.standard
        let due = defaults.double(forKey: Self.dueKey)
        guard due > 0 else { return nil }
        let date = Date(timeIntervalSince1970: due)
        let steps = defaults.integer(forKey: Self.stepsKey)
        let until = date.timeIntervalSinceNow
        if until >= 1 {
            scheduleBreakDue(at: date, stepTarget: steps)
            return nil
        }
        defaults.removeObject(forKey: Self.dueKey)
        if -until < 15 * 60 {
            return Date()
        }
        return nil
    }

    func scheduleBreakDue(at date: Date?, stepTarget: Int) {
        let center = UNUserNotificationCenter.current()
        let defaults = UserDefaults.standard
        guard let date else {
            defaults.removeObject(forKey: Self.dueKey)
            center.removePendingNotificationRequests(withIdentifiers: [Self.dueIdentifier])
            return
        }
        defaults.set(date.timeIntervalSince1970, forKey: Self.dueKey)
        defaults.set(stepTarget, forKey: Self.stepsKey)
        let interval = date.timeIntervalSinceNow
        guard interval >= 1 else { return }
        registerCategory()
        let request = UNNotificationRequest(
            identifier: Self.dueIdentifier,
            content: content(stepTarget: stepTarget),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        )
        center.add(request)
    }

    func notifyBreakStarted(stepTarget: Int) {
        registerCategory()
        let request = UNNotificationRequest(
            identifier: Self.requestIdentifier,
            content: content(stepTarget: stepTarget),
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }

    func clear() {
        let center = UNUserNotificationCenter.current()
        let ids = [Self.requestIdentifier, Self.dueIdentifier]
        center.removeDeliveredNotifications(withIdentifiers: ids)
        center.removePendingNotificationRequests(withIdentifiers: ids)
    }

    private func content(stepTarget: Int) -> UNMutableNotificationContent {
        let content = UNMutableNotificationContent()
        content.title = "Time to stand"
        content.body = "\(stepTarget) steps to unlock"
        content.sound = .default
        content.categoryIdentifier = Self.categoryIdentifier
        content.userInfo = ["event": "startBreak", "stepTarget": stepTarget]
        return content
    }

    private func registerCategory() {
        let start = UNNotificationAction(
            identifier: Self.startBreakAction,
            title: "Start Break",
            options: [.foreground]
        )
        let watch = UNNotificationAction(
            identifier: Self.openWatchAction,
            title: "Open Watch App",
            options: [.foreground]
        )
        let category = UNNotificationCategory(
            identifier: Self.categoryIdentifier,
            actions: [start, watch],
            intentIdentifiers: [],
            options: []
        )
        UNUserNotificationCenter.current().setNotificationCategories([category])
    }
}
