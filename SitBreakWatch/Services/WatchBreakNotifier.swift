import Foundation
import SitBreakCore
import UserNotifications

@MainActor
final class WatchBreakNotifier: BreakNotifying {
    static let requestIdentifier = "sitbreak.watch.break-started"
    static let dueIdentifier = "sitbreak.watch.break-due"

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func scheduleBreakDue(at date: Date?, stepTarget: Int) {
        let center = UNUserNotificationCenter.current()
        guard let date else {
            center.removePendingNotificationRequests(withIdentifiers: [Self.dueIdentifier])
            return
        }
        let interval = date.timeIntervalSinceNow
        guard interval >= 1 else { return }
        let request = UNNotificationRequest(
            identifier: Self.dueIdentifier,
            content: content(stepTarget: stepTarget),
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: interval, repeats: false)
        )
        center.add(request)
    }

    func notifyBreakStarted(stepTarget: Int) {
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
        content.interruptionLevel = .timeSensitive
        return content
    }
}
