import XCTest
@testable import SitBreakCore

final class SitBreakSettingsTests: XCTestCase {
    func testCanonicalDefaults() {
        let settings = SitBreakSettings.default
        XCTAssertEqual(settings.sitDuration, 30 * 60)
        XCTAssertEqual(settings.stepTarget, 150)
        XCTAssertTrue(settings.aptResetEnabled)
        XCTAssertEqual(settings.aptResetDuration, 30)
        XCTAssertTrue(settings.holdForMicrophone)
    }

    func testOlderSavedSettingsKeepTheMicrophoneHoldOn() throws {
        let json = """
        {"sitDuration":900,"stepTarget":80,"aptResetEnabled":false,"aptResetDuration":30}
        """.data(using: .utf8)!
        let settings = try JSONDecoder().decode(SitBreakSettings.self, from: json)
        XCTAssertEqual(settings.sitDuration, 900)
        XCTAssertEqual(settings.stepTarget, 80)
        XCTAssertFalse(settings.aptResetEnabled)
        XCTAssertTrue(settings.holdForMicrophone)
    }

    func testInitOmittingAPTStillEnablesReset() {
        let settings = SitBreakSettings(sitDuration: 30 * 60, stepTarget: 150)
        XCTAssertTrue(settings.aptResetEnabled)
    }
}
