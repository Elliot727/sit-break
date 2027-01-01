import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct MacBLEWritePolicyTests {
    @Test func acceptsUnlockMatchingActiveBreak() {
        var gate = BreakUnlockGate()
        gate.enterActiveBreak(now: Date(timeIntervalSince1970: 1_700_000_000))
        let policy = MacBLEWritePolicy(gate: gate, phase: .activeBreak, stepTarget: 150)
        let payload = SitBreakBLEProtocol.UnlockPayload(
            steps: 150,
            aptResetCompleted: true,
            breakID: gate.currentBreakID
        )
        #expect(policy.acceptsUnlock(payload, now: Date(timeIntervalSince1970: 1_700_000_010)))
    }

    @Test func rejectsUnlockForWrongBreak() {
        var gate = BreakUnlockGate()
        gate.enterActiveBreak(now: Date(timeIntervalSince1970: 1_700_000_000))
        let policy = MacBLEWritePolicy(gate: gate, phase: .activeBreak, stepTarget: 150)
        let payload = SitBreakBLEProtocol.UnlockPayload(
            steps: 150,
            aptResetCompleted: true,
            breakID: gate.currentBreakID &+ 1
        )
        #expect(!policy.acceptsUnlock(payload, now: Date(timeIntervalSince1970: 1_700_000_010)))
    }
}
