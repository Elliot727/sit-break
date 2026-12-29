import Foundation

/// What the phone or watch should do with the local "time to stand" alert.
public enum BreakAlertCommand: Equatable, Sendable {
    case none
    case cancelScheduled
    case schedule(Date, stepTarget: Int)
    /// Post now, and drop any pending scheduled alert.
    case deliverNow(stepTarget: Int)
}

/// Decides when a companion alerts. The banner is armed from the Mac sit anchor
/// so it does not wait for the break-started packet.
public struct BreakAlertPlanner: Equatable, Sendable {
    public private(set) var scheduledDue: Date?
    public private(set) var lastDelivery: Date?
    /// A due time this close is already firing. Leave it alone.
    public var imminentWindow: TimeInterval = 5
    /// Ignore a second alert inside this window.
    public var duplicateWindow: TimeInterval = 45
    /// Ignore a due time older than this. The break is over.
    public var staleLimit: TimeInterval = 15 * 60

    public init() {}

    public mutating func receiveDue(_ date: Date?, stepTarget: Int, now: Date = Date()) -> BreakAlertCommand {
        guard let date else {
            guard let scheduledDue else { return .none }
            let remaining = scheduledDue.timeIntervalSince(now)
            // About to fire. Leave that banner alone, including a one-second grace.
            if remaining > -1, remaining <= imminentWindow {
                return .none
            }
            self.scheduledDue = nil
            return .cancelScheduled
        }
        let remaining = date.timeIntervalSince(now)
        if remaining < -staleLimit {
            return .none
        }
        if let scheduledDue, abs(scheduledDue.timeIntervalSince(date)) < 1.5 {
            return .none
        }
        if remaining < 1 {
            return deliverNow(stepTarget: stepTarget, now: now)
        }
        scheduledDue = date
        return .schedule(date, stepTarget: stepTarget)
    }

    /// A banner that already fired. Used when the app opens after the due time
    /// so connecting to an in-progress break does not post a second one.
    public mutating func suppressDuplicates(since date: Date) {
        if let lastDelivery, lastDelivery > date { return }
        lastDelivery = date
    }

    public mutating func breakStarted(stepTarget: Int, now: Date = Date()) -> BreakAlertCommand {
        if let scheduledDue, scheduledDue.timeIntervalSince(now) <= imminentWindow {
            // On time, or the Mac locked during grace after the banner already fired.
            lastDelivery = now
            self.scheduledDue = nil
            return .none
        }
        return deliverNow(stepTarget: stepTarget, now: now)
    }

    private mutating func deliverNow(stepTarget: Int, now: Date) -> BreakAlertCommand {
        if let lastDelivery, now.timeIntervalSince(lastDelivery) < duplicateWindow {
            return .none
        }
        scheduledDue = nil
        lastDelivery = now
        return .deliverNow(stepTarget: stepTarget)
    }
}
