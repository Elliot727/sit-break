import XCTest
@testable import SitBreakCore

final class SitBreakServicesTests: XCTestCase {
    func testCompanionPhasesAreDistinct() {
        let phases: [CompanionBreakPhase] = [.idle, .walking, .aptReset, .sending, .complete]
        XCTAssertEqual(Set(phases.map { String(describing: $0) }).count, 5)
    }

    func testStatusPayloadUsesPhaseRawValue() {
        let payload = SitBreakBLEProtocol.StatusPayload(phase: .activeBreak)
        XCTAssertEqual(payload.state, SitBreakPhase.activeBreak.rawValue)
        XCTAssertEqual(payload.state, "activeBreak")
        XCTAssertEqual(payload.companionLabel, "On a break")
    }
}
