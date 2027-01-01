import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct BreakUnlockGateTests {
    @Test func rejectsWrongCommandLowStepsAndExpiredWindow() {
        var gate = BreakUnlockGate()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        gate.enterActiveBreak(now: now)
        let id = gate.currentBreakID
        var wrongCommand = UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: id)
        wrongCommand.command = "START"
        #expect(
            gate.result(wrongCommand, phase: .activeBreak, stepTarget: 150, now: now) == .rejected
        )
        #expect(
            gate.result(
                UnlockPayload.unlock(steps: 10, aptResetCompleted: true, breakID: id),
                phase: .activeBreak,
                stepTarget: 150,
                now: now
            ) == .rejected
        )
        #expect(
            gate.result(
                UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: id),
                phase: .activeBreak,
                stepTarget: 150,
                now: now
            ) == .unlock
        )
        gate.noteAccepted(now: now, window: 5)
        #expect(
            gate.result(
                UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: id),
                phase: .sitting,
                stepTarget: 150,
                now: now.addingTimeInterval(2)
            ) == .acknowledge
        )
        #expect(
            gate.result(
                UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: id),
                phase: .sitting,
                stepTarget: 150,
                now: now.addingTimeInterval(6)
            ) == .rejected
        )
    }
}
