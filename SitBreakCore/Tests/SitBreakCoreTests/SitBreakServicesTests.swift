import XCTest
@testable import SitBreakCore

final class SitBreakServicesTests: XCTestCase {
    func testCompanionPhasesAreDistinct() {
        let phases: [CompanionBreakPhase] = [.idle, .walking, .aptReset, .sending, .complete]
        XCTAssertEqual(Set(phases.map { String(describing: $0) }).count, 5)
    }

    func testStatusPayloadUsesPhaseRawValue() {
        let payload = SitBreakBLEProtocol.StatusPayload(phase: .dimRamp)
        XCTAssertEqual(payload.state, SitBreakPhase.dimRamp.rawValue)
        XCTAssertEqual(payload.state, "dimRamp")
        XCTAssertEqual(payload.companionLabel, "Starting break")
    }
}
