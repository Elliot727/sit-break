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

    func requestPermission() {
        registerCategory()
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func scheduleBreakDue(at date: Date?, stepTarget: Int) {
        let center = UNUserNotificationCenter.current()
        guard let date else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.dueIdentifier])
            return
        }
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
        content.interruptionLevel = .timeSensitive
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
