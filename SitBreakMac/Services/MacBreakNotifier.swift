import Foundation
import SitBreakCore
import UserNotifications

@MainActor
final class MacBreakNotifier: BreakNotifying {
    private let identifier = "sitbreak.break-started"

    func requestPermission() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func scheduleBreakDue(at date: Date?, stepTarget: Int, breakID: Int) {}

    func notifyBreakStarted(stepTarget: Int, breakID: Int) {
        let content = UNMutableNotificationContent()
        content.title = "Time to stand"
        content.body = "\(stepTarget) steps to unlock"
        content.sound = .default
        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    func clear() {
        UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: [identifier])
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [identifier])
    }
}
