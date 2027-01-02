import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct MacUnlockPendingConfigTests {
    @Test func echoHoldsUntilStatusMatches() {
        var echo = MacUnlockPendingConfig()
        echo.noteSent(
            stepTarget: 200,
            aptResetEnabled: false,
            sitDurationMinutes: 45,
            holdForMicrophone: false,
            showLiveActivity: false
        )
        #expect(!echo.shouldPublishStepTarget)
        #expect(!echo.shouldPublishAPT)
        #expect(!echo.shouldPublishSitDuration)
        #expect(!echo.shouldPublishHoldForMicrophone)
        #expect(!echo.shouldPublishShowLiveActivity)

        echo.apply(StatusPayload(phase: .sitting, stepTarget: 150, aptResetEnabled: true, sitDuration: 30 * 60))
        #expect(echo.stepTarget == 200)
        #expect(echo.aptResetEnabled == false)
        #expect(!echo.shouldPublishHoldForMicrophone)
        #expect(!echo.shouldPublishShowLiveActivity)

        echo.apply(
            StatusPayload(
                phase: .sitting,
                holdForMicrophone: false,
                showLiveActivity: false,
                stepTarget: 200,
                aptResetEnabled: false,
                sitDuration: 45 * 60
            )
        )
        #expect(echo.shouldPublishStepTarget)
        #expect(echo.shouldPublishAPT)
        #expect(echo.shouldPublishSitDuration)
        #expect(echo.shouldPublishHoldForMicrophone)
        #expect(echo.shouldPublishShowLiveActivity)
    }

    @Test func droppedLinkClearsSitAndHoldOnly() {
        var echo = MacUnlockPendingConfig()
        echo.noteSent(
            stepTarget: 180,
            aptResetEnabled: true,
            sitDurationMinutes: 30,
            holdForMicrophone: true,
            showLiveActivity: false
        )
        echo.clearSitAndHoldEcho()
        #expect(echo.stepTarget == 180)
        #expect(echo.aptResetEnabled == true)
        #expect(echo.shouldPublishSitDuration)
        #expect(echo.shouldPublishHoldForMicrophone)
        #expect(echo.shouldPublishShowLiveActivity)
    }
}
