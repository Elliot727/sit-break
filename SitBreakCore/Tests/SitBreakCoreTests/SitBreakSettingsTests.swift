import XCTest
@testable import SitBreakCore

final class SitBreakSettingsTests: XCTestCase {
    func testCanonicalDefaults() {
        let settings = SitBreakSettings.default
        XCTAssertEqual(settings.sitDuration, 30 * 60)
        XCTAssertEqual(settings.stepTarget, 150)
        XCTAssertTrue(settings.aptResetEnabled)
        XCTAssertEqual(settings.aptResetDuration, 30)
    }

    func testInitOmittingAPTStillEnablesReset() {
        let settings = SitBreakSettings(sitDuration: 30 * 60, stepTarget: 150)
        XCTAssertTrue(settings.aptResetEnabled)
    }
}
