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
        #expect(settings.showLiveActivity)
        #expect(settings.idleCreditThreshold == 10 * 60)
        #expect(settings.idleCreditMinutes == 10)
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
        #expect(settings.showLiveActivity)
        #expect(settings.idleCreditThreshold == 10 * 60)
    }

    @Test func initOmittingAPTStillEnablesReset() {
        let settings = SitBreakSettings(sitDuration: 30 * 60, stepTarget: 150)
        #expect(settings.aptResetEnabled)
    }

    @Test func loadFallsBackWhenJSONIsCorrupt() {
        let suite = "sitbreak.tests.settings.corrupt"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defaults.set(Data("not-json".utf8), forKey: "sitbreak.settings.v1")
        #expect(SitBreakSettings.load(from: defaults) == .default)
    }

    @Test func loadSaveRoundTrip() {
        let suite = "sitbreak.tests.settings.roundtrip"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        var settings = SitBreakSettings.default
        settings.sitDurationMinutes = 45
        settings.stepTarget = 200
        settings.holdForMicrophone = false
        settings.showLiveActivity = false
        settings.idleCreditMinutes = 15
        settings.save(to: defaults)
        let loaded = SitBreakSettings.load(from: defaults)
        #expect(loaded.sitDurationMinutes == 45)
        #expect(loaded.stepTarget == 200)
        #expect(!loaded.holdForMicrophone)
        #expect(!loaded.showLiveActivity)
        #expect(loaded.idleCreditMinutes == 15)
    }

    @Test func sitDurationMinutesClampsToAtLeastOne() {
        var settings = SitBreakSettings.default
        settings.sitDurationMinutes = 0
        #expect(settings.sitDurationMinutes == 1)
        #expect(settings.sitDuration == 60)
    }

    @Test func applyingConfigSnapsSitLengthAndClampsSteps() {
        let settings = SitBreakSettings.default
        let next = settings.applying(
            .init(
                stepTarget: 9_999,
                aptResetEnabled: false,
                sitDurationMinutes: 17,
                holdForMicrophone: false,
                showLiveActivity: false
            )
        )
        #expect(next?.stepTarget == 500)
        #expect(next?.aptResetEnabled == false)
        #expect(next?.sitDurationMinutes == 15)
        #expect(next?.holdForMicrophone == false)
        #expect(next?.showLiveActivity == false)
        #expect(next?.idleCreditThreshold == 10 * 60.0)
        var invalid = SitBreakBLEProtocol.ConfigPayload(stepTarget: 150, aptResetEnabled: true)
        invalid.command = "NOPE"
        #expect(settings.applying(invalid) == nil)
    }

    @Test func applyingFourByteConfigLeavesSitAndHold() {
        var settings = SitBreakSettings.default
        settings.sitDurationMinutes = 40
        settings.holdForMicrophone = false
        settings.showLiveActivity = false
        settings.idleCreditMinutes = 20
        let next = settings.applying(.init(stepTarget: 80, aptResetEnabled: false))
        #expect(next?.stepTarget == 80)
        #expect(next?.sitDurationMinutes == 40)
        #expect(next?.holdForMicrophone == false)
        #expect(next?.showLiveActivity == false)
        #expect(next?.idleCreditMinutes == 20)
    }
}
