import Foundation

/// Drops duplicate WatchConnectivity step pings and rate-limits to about one per second.
public struct StepPingCoalescer: Equatable, Sendable {
    public static let minInterval: TimeInterval = 1

    public var lastSentCount: Int?
    public var lastSentAt: Date?
    public var pending: Int?

    public init() {}

    /// Returns the count to send now, or `nil` if it should wait or is unchanged.
    public mutating func note(_ count: Int, now: Date = Date()) -> Int? {
        let value = max(0, count)
        if lastSentCount == value {
            pending = nil
            return nil
        }
        if let lastSentAt, now.timeIntervalSince(lastSentAt) < Self.minInterval {
            pending = value
            return nil
        }
        lastSentCount = value
        lastSentAt = now
        pending = nil
        return value
    }

    /// Sends a waiting changed count once the interval has elapsed.
    public mutating func flush(now: Date = Date()) -> Int? {
        guard let pending else { return nil }
        return note(pending, now: now)
    }

    public mutating func reset() {
        lastSentCount = nil
        lastSentAt = nil
        pending = nil
    }
}
