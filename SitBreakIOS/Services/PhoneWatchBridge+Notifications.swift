import Foundation
import SitBreakCore
@preconcurrency import UserNotifications

extension PhoneWatchBridge {
    func handleNotificationAction(_ identifier: String, breakID: Int, delivered: Date) {
        guard shouldHonorNotification(breakID: breakID, delivered: delivered, macPhase: session.ble.remotePhase) else {
            return
        }
        switch identifier {
        case IOSBreakNotifier.startBreakAction, UNNotificationDefaultActionIdentifier:
            session.startBreak()
        case IOSBreakNotifier.openWatchAction:
            pingStartBreak()
        default:
            break
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifier = response.actionIdentifier
        let breakID = response.notification.request.content.userInfo["breakID"] as? Int ?? 0
        let delivered = response.notification.date
        completionHandler()
        Task { @MainActor in
            self.handleNotificationAction(identifier, breakID: breakID, delivered: delivered)
        }
    }
}
