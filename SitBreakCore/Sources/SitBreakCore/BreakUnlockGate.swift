import Foundation

/// Mac-side check that an unlock write names the break that is actually locked.
public struct BreakUnlockGate: Equatable, Sendable {
    public var currentBreakID: UInt32
    public var acceptedBreakID: UInt32
    public var acceptedUntil: Date?

    public init(currentBreakID: UInt32 = 0, acceptedBreakID: UInt32 = 0, acceptedUntil: Date? = nil) {
        self.currentBreakID = currentBreakID
        self.acceptedBreakID = acceptedBreakID
        self.acceptedUntil = acceptedUntil
    }

    /// Call once when the Mac enters `activeBreak`. A later break gets a new id.
    public mutating func enterActiveBreak(now: Date = Date()) {
        currentBreakID = BreakIdentity.nextWire(previous: max(currentBreakID, acceptedBreakID))
    }

    public mutating func noteAccepted(now: Date = Date(), window: TimeInterval = 45) {
        acceptedBreakID = currentBreakID
        acceptedUntil = now.addingTimeInterval(window)
    }

    public func accepts(
        _ payload: SitBreakBLEProtocol.UnlockPayload,
        phase: SitBreakPhase,
        stepTarget: Int,
        now: Date = Date()
    ) -> Bool {
        guard payload.command == SitBreakBLEProtocol.unlockCommand else { return false }
        guard payload.steps >= stepTarget else { return false }
        guard payload.breakID != 0 else { return false }
        if phase == .activeBreak {
            return payload.breakID == currentBreakID
        }
        if let acceptedUntil, now < acceptedUntil, payload.breakID == acceptedBreakID {
            return true
        }
        return false
    }

    /// Mac peripheral outcome: unlock the live lock, or ack a second device
    /// finishing the same break inside the accept window.
    public func result(
        _ payload: SitBreakBLEProtocol.UnlockPayload,
        phase: SitBreakPhase,
        stepTarget: Int,
        now: Date = Date()
    ) -> BreakUnlockResult {
        guard accepts(payload, phase: phase, stepTarget: stepTarget, now: now) else {
            return .rejected
        }
        return phase == .activeBreak ? .unlock : .acknowledge
    }
}

public enum BreakUnlockResult: Equatable, Sendable {
    case rejected
    case unlock
    case acknowledge
}
