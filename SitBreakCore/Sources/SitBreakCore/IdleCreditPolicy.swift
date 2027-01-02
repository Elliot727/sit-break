import Foundation

/// What to do with the sit timer given HID idle time.
public enum IdleCreditDecision: Equatable, Sendable {
    /// Input is current. Sit time may keep accumulating.
    case none
    /// Away, but not long enough to count as a break.
    case pause
    /// Away long enough to treat as a real break and reset the sit timer.
    case reset
}

/// Classifies idle seconds against the lunch-length reset threshold.
///
/// The Mac already pauses counting via `noteIdle` and keeps counting through
/// short reading pauses via `notePresent`. This policy only decides when a
/// long stretch of no keyboard or mouse input should wipe the sit.
public struct IdleCreditPolicy: Equatable, Sendable {
    public var resetThreshold: TimeInterval

    public init(resetThreshold: TimeInterval) {
        self.resetThreshold = resetThreshold
    }

    public init(settings: SitBreakSettings) {
        self.resetThreshold = settings.idleCreditThreshold
    }

    public func decision(idleSeconds: TimeInterval) -> IdleCreditDecision {
        let idle = max(0, idleSeconds)
        let threshold = max(0, resetThreshold)
        if threshold == 0 {
            return idle == 0 ? .none : .pause
        }
        if idle == 0 { return .none }
        if idle < threshold { return .pause }
        return .reset
    }
}
