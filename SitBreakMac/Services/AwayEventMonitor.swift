import AppKit
import Foundation
import SitBreakCore

/// Observes sleep, display sleep, screen lock, and session switch.
/// Sit-timer decisions live in `AwayTracker`; this type only forwards events.
@MainActor
final class AwayEventMonitor {
    private let observers: [NSObjectProtocol]

    init(
        onBegan: @escaping @MainActor @Sendable (AwayReason, Date) -> Void,
        onEnded: @escaping @MainActor @Sendable (AwayReason, Date) -> Void
    ) {
        observers = Self.makeObservers(onBegan: onBegan, onEnded: onEnded)
        // Tokens must stay retained; dropping them unregisters the notifications.
        precondition(observers.count == 8)
    }

    private static func makeObservers(
        onBegan: @escaping @MainActor @Sendable (AwayReason, Date) -> Void,
        onEnded: @escaping @MainActor @Sendable (AwayReason, Date) -> Void
    ) -> [NSObjectProtocol] {
        let workspace = NSWorkspace.shared.notificationCenter
        var tokens: [NSObjectProtocol] = [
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
        tokens.append(
            observe(
                distributed,
                NSNotification.Name("com.apple.screenIsLocked"),
                begin: .screenLock,
                onBegan: onBegan
            )
        )
        tokens.append(
            observe(
                distributed,
                NSNotification.Name("com.apple.screenIsUnlocked"),
                end: .screenLock,
                onEnded: onEnded
            )
        )
        return tokens
    }

    private static func observe(
        _ center: NotificationCenter,
        _ name: NSNotification.Name,
        begin reason: AwayReason,
        onBegan: @escaping @MainActor @Sendable (AwayReason, Date) -> Void
    ) -> NSObjectProtocol {
        let handler: @Sendable (Notification) -> Void = { _ in
            let now = Date()
            Task { @MainActor in
                onBegan(reason, now)
            }
        }
        return center.addObserver(forName: name, object: nil, queue: nil, using: handler)
    }

    private static func observe(
        _ center: NotificationCenter,
        _ name: NSNotification.Name,
        end reason: AwayReason,
        onEnded: @escaping @MainActor @Sendable (AwayReason, Date) -> Void
    ) -> NSObjectProtocol {
        let handler: @Sendable (Notification) -> Void = { _ in
            let now = Date()
            Task { @MainActor in
                onEnded(reason, now)
            }
        }
        return center.addObserver(forName: name, object: nil, queue: nil, using: handler)
    }
}
