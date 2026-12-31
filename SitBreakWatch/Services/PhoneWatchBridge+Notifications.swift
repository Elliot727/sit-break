import Foundation
import SitBreakCore
@preconcurrency import UserNotifications

extension PhoneWatchBridge {
    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let breakID = response.notification.request.content.userInfo["breakID"] as? Int ?? 0
        let delivered = response.notification.date
        completionHandler()
        Task { @MainActor in
            guard self.shouldHonorNotification(
                breakID: breakID,
                delivered: delivered,
                macPhase: self.session.ble.remotePhase
            ) else { return }
            self.session.startBreak()
        }
    }
}
