import AppKit
import Foundation
import SitBreakCore

/// Observes sleep, display sleep, screen lock, and session switch.
/// Sit-timer decisions live in `AwayTracker`; this type only forwards events.
///
/// Not `@MainActor`: `queue: nil` delivers on the posting thread, and
/// `DistributedNotificationCenter` often posts off the main queue. Handlers are
/// formed here as nonisolated `@Sendable` closures and hop to the main actor.
final class AwayEventMonitor {
    private let registrations: [Registration]

    init(
        onBegan: @escaping @MainActor @Sendable (AwayReason, Date) -> Void,
        onEnded: @escaping @MainActor @Sendable (AwayReason, Date) -> Void
    ) {
        registrations = Self.makeRegistrations(onBegan: onBegan, onEnded: onEnded)
        // Tokens must stay retained until `deinit` unregisters them.
        precondition(registrations.count == 8)
    }

    deinit {
        for item in registrations {
            item.center.removeObserver(item.token)
        }
    }

    private struct Registration {
        let center: NotificationCenter
        let token: NSObjectProtocol
    }

    private static func makeRegistrations(
        onBegan: @escaping @MainActor @Sendable (AwayReason, Date) -> Void,
        onEnded: @escaping @MainActor @Sendable (AwayReason, Date) -> Void
    ) -> [Registration] {
        let workspace = NSWorkspace.shared.notificationCenter
        var items: [Registration] = [
            observe(workspace, NSWorkspace.willSleepNotification, begin: .systemSleep, onBegan: onBegan),
            observe(workspace, NSWorkspace.didWakeNotification, end: .systemSleep, onEnded: onEnded),
            observe(workspace, NSWorkspace.screensDidSleepNotification, begin: .displaySleep, onBegan: onBegan),
            observe(workspace, NSWorkspace.screensDidWakeNotification, end: .displaySleep, onEnded: onEnded),
            observe(
                workspace,
                NSWorkspace.sessionDidResignActiveNotification,
                begin: .sessionInactive,
                onBegan: onBegan
            ),
            observe(
                workspace,
                NSWorkspace.sessionDidBecomeActiveNotification,
                end: .sessionInactive,
                onEnded: onEnded
            ),
        ]
        let distributed = DistributedNotificationCenter.default()
        items.append(
            observe(
                distributed,
                NSNotification.Name("com.apple.screenIsLocked"),
                begin: .screenLock,
                onBegan: onBegan
            )
        )
        items.append(
            observe(
                distributed,
                NSNotification.Name("com.apple.screenIsUnlocked"),
                end: .screenLock,
                onEnded: onEnded
            )
        )
        return items
    }

    private static func observe(
        _ center: NotificationCenter,
        _ name: NSNotification.Name,
        begin reason: AwayReason,
        onBegan: @escaping @MainActor @Sendable (AwayReason, Date) -> Void
    ) -> Registration {
        let handler: @Sendable (Notification) -> Void = { _ in
            let now = Date()
            Task { @MainActor in
                onBegan(reason, now)
            }
        }
        let token = center.addObserver(forName: name, object: nil, queue: nil, using: handler)
        return Registration(center: center, token: token)
    }

    private static func observe(
        _ center: NotificationCenter,
        _ name: NSNotification.Name,
        end reason: AwayReason,
        onEnded: @escaping @MainActor @Sendable (AwayReason, Date) -> Void
    ) -> Registration {
        let handler: @Sendable (Notification) -> Void = { _ in
            let now = Date()
            Task { @MainActor in
                onEnded(reason, now)
            }
        }
        let token = center.addObserver(forName: name, object: nil, queue: nil, using: handler)
        return Registration(center: center, token: token)
    }
}
