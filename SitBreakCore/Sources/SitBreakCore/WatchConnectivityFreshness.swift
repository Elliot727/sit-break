import Foundation

/// Phone ↔ Watch user-info and message age. Stale packets must not start a walk.
public enum WatchConnectivityFreshness {
    public static let staleLimit: TimeInterval = 20 * 60

    public static func isFresh(sentAt: Double, now: Date = Date()) -> Bool {
        guard sentAt > 0 else { return false }
        return now.timeIntervalSince1970 - sentAt <= staleLimit
    }
}

/// Typed WatchConnectivity fields. Apps still unpack `[String: Any]` at the session seam.
public struct WatchConnectivityEnvelope: Equatable, Sendable {
    public var event: String?
    public var sentAt: Double
    public var breakID: Int
    public var count: Int
    public var stepTarget: Int?
    public var dueAt: Double?
    public var walkOwner: WalkOwner?
    public var pairedMacID: String?
    public var pairedSecret: String?
    public var pairedEpoch: Int?

    public init(
        event: String?,
        sentAt: Double,
        breakID: Int,
        count: Int = 0,
        stepTarget: Int? = nil,
        dueAt: Double? = nil,
        walkOwner: WalkOwner? = nil,
        pairedMacID: String? = nil,
        pairedSecret: String? = nil,
        pairedEpoch: Int? = nil
    ) {
        self.event = event
        self.sentAt = sentAt
        self.breakID = breakID
        self.count = count
        self.stepTarget = stepTarget
        self.dueAt = dueAt
        self.walkOwner = walkOwner
        self.pairedMacID = pairedMacID
        self.pairedSecret = pairedSecret
        self.pairedEpoch = pairedEpoch
    }

    public func isFresh(at now: Date = Date()) -> Bool {
        WatchConnectivityFreshness.isFresh(sentAt: sentAt, now: now)
    }

    public func age(at now: Date = Date()) -> TimeInterval {
        sentAt > 0 ? now.timeIntervalSince1970 - sentAt : TimeInterval.greatestFiniteMagnitude
    }
}
