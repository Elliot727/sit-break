import Foundation

/// Injectable clock so tests can advance time without sleeping.
@MainActor
public protocol SitBreakClock: AnyObject {
    var now: Date { get }
}

/// Wall clock. Use on device; tests should inject `ManualClock`.
@MainActor
public final class SystemClock: SitBreakClock {
    public init() {}
    public var now: Date { Date() }
}

/// Deterministic clock for tests and previews.
@MainActor
public final class ManualClock: SitBreakClock {
    public var now: Date

    public init(now: Date = Date(timeIntervalSince1970: 1_700_000_000)) {
        self.now = now
    }

    public func advance(_ interval: TimeInterval) {
        now = now.addingTimeInterval(interval)
    }
}
