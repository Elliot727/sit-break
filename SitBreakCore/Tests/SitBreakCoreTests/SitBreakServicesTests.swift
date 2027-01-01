import Testing
@testable import SitBreakCore

@Suite
struct SitBreakServicesTests {
    @Test func companionPhasesAreDistinct() {
        let phases: [CompanionBreakPhase] = [.idle, .walking, .aptReset, .sending, .complete]
        #expect(Set(phases.map { String(describing: $0) }).count == 5)
    }

    @Test func statusPayloadUsesPhaseRawValue() {
        let payload = SitBreakBLEProtocol.StatusPayload(phase: .activeBreak)
        #expect(payload.state == SitBreakPhase.activeBreak.rawValue)
        #expect(payload.state == "activeBreak")
        #expect(payload.companionLabel == "On a break")
    }
}
