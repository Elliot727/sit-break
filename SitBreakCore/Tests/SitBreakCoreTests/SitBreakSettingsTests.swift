import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct SitBreakSettingsTests {
    @Test func canonicalDefaults() {
        let settings = SitBreakSettings.default
        #expect(settings.sitDuration == 30 * 60)
        #expect(settings.stepTarget == 150)
        #expect(settings.aptResetEnabled)
        #expect(settings.aptResetDuration == 30)
        #expect(settings.holdForMicrophone)
    }

    @Test func olderSavedSettingsKeepTheMicrophoneHoldOn() throws {
        let json = """
        {"sitDuration":900,"stepTarget":80,"aptResetEnabled":false,"aptResetDuration":30}
        """.data(using: .utf8)!
        let settings = try JSONDecoder().decode(SitBreakSettings.self, from: json)
        #expect(settings.sitDuration == 900)
        #expect(settings.stepTarget == 80)
        #expect(!settings.aptResetEnabled)
        #expect(settings.holdForMicrophone)
    }

    @Test func initOmittingAPTStillEnablesReset() {
        let settings = SitBreakSettings(sitDuration: 30 * 60, stepTarget: 150)
        #expect(settings.aptResetEnabled)
    }
}
