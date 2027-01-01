import Foundation

/// Snapshot the Mac BLE radio uses to accept or reject an unlock ATT write
/// without hopping a `CBATTRequest` onto the main actor.
public struct MacBLEWritePolicy: Equatable, Sendable {
    public var gate: BreakUnlockGate
    public var phase: SitBreakPhase
    public var stepTarget: Int

    public init(
        gate: BreakUnlockGate = BreakUnlockGate(),
        phase: SitBreakPhase = .idle,
        stepTarget: Int = 150
    ) {
        self.gate = gate
        self.phase = phase
        self.stepTarget = stepTarget
    }

    public func acceptsUnlock(_ payload: SitBreakBLEProtocol.UnlockPayload, now: Date = Date()) -> Bool {
        gate.accepts(payload, phase: phase, stepTarget: stepTarget, now: now)
    }
}
