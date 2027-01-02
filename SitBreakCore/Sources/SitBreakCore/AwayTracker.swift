import Foundation

/// Why the Mac is not counting sit time. Overlapping reasons stay away until all clear.
public enum AwayReason: Hashable, Sendable {
    /// `NSWorkspace.willSleepNotification` / `didWakeNotification`.
    case systemSleep
    /// `NSWorkspace.screensDidSleepNotification` / `screensDidWakeNotification`.
    case displaySleep
    /// `com.apple.screenIsLocked` / `com.apple.screenIsUnlocked`.
    case screenLock
    /// `NSWorkspace.sessionDidResignActiveNotification` / `sessionDidBecomeActiveNotification`.
    case sessionInactive
}

/// Sit-timer effect of an away begin/end. The Mac service applies this to the engine.
public enum AwaySitAction: Equatable, Sendable {
    case none
    /// Stop accruing sit time (count as standing). Do not tick the engine until return.
    case stopAccruing
    /// Away was under the reset threshold. Continue the same sit window.
    case resumeSit
    /// Away met the reset threshold while sitting. Start a fresh sit window.
    case resetSitTimer
    /// Break was active and away was short. Keep the break and re-show the overlay.
    case restoreBreak
    /// Break was active and away met the reset threshold. Count it as a completed stand (hit).
    case creditBreak
}

/// Sleep, lock, and session-switch events in; sit-timer action out.
///
/// Wall-clock timestamps only: timers do not run during sleep. Nested reasons
/// (lid close plus screen lock) keep the earliest `began` time until the last
/// reason ends.
///
/// Active break while the Mac sleeps or locks:
/// - Away shorter than `resetThreshold` → `restoreBreak` (overlay and BLE stay pending).
/// - Away of `resetThreshold` or more → `creditBreak` (they were standing long enough).
public struct AwayTracker: Equatable, Sendable {
    /// Same 10-minute idea as idle credit: a long enough away resets the sit.
    public static let resetThreshold: TimeInterval = 10 * 60

    public private(set) var reasons: Set<AwayReason> = []
    public private(set) var awaySince: Date?

    public init() {}

    public var isAway: Bool { awaySince != nil }

    /// First reason stops accruing. Further reasons while already away are a no-op.
    public mutating func began(_ reason: AwayReason, at date: Date) -> AwaySitAction {
        let wasAway = isAway
        reasons.insert(reason)
        if awaySince == nil {
            awaySince = date
        }
        return wasAway ? .none : .stopAccruing
    }

    /// Emits a return action only when every reason has cleared.
    public mutating func ended(
        _ reason: AwayReason,
        at date: Date,
        breakActive: Bool
    ) -> AwaySitAction {
        guard reasons.contains(reason) else { return .none }
        reasons.remove(reason)
        guard reasons.isEmpty else { return .none }
        guard let start = awaySince else { return .none }
        awaySince = nil
        let duration = max(0, date.timeIntervalSince(start))
        if duration >= Self.resetThreshold {
            return breakActive ? .creditBreak : .resetSitTimer
        }
        return breakActive ? .restoreBreak : .resumeSit
    }
}
