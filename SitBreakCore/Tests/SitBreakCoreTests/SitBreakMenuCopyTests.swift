import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct SitBreakMenuCopyTests {
    @Test func formatClampsNegativeIntervals() {
        #expect(SitBreakMenuCopy.format(-3) == "0:00")
        #expect(SitBreakMenuCopy.format(84) == "1:24")
        #expect(SitBreakMenuCopy.format(29 * 60 + 37) == "29:37")
    }

    @Test func pauseAndMicrophoneBeatPhaseCopy() {
        #expect(
            SitBreakMenuCopy.statusText(phase: .sitting, manualPaused: true, microphoneHold: true) == "Paused"
        )
        #expect(
            SitBreakMenuCopy.statusText(phase: .sitting, manualPaused: false, microphoneHold: true)
                == "Microphone in use"
        )
        #expect(
            SitBreakMenuCopy.statusText(phase: .approachingLock, manualPaused: false, microphoneHold: false)
                == "Waiting for a pause"
        )
        #expect(SitBreakMenuCopy.symbol(phase: .sitting, manualPaused: true, microphoneHold: false) == "pause.fill")
        #expect(SitBreakMenuCopy.symbol(phase: .sitting, manualPaused: false, microphoneHold: true) == "mic.fill")
        #expect(SitBreakMenuCopy.symbol(phase: .activeBreak, manualPaused: false, microphoneHold: false) == "figure.walk")
        #expect(
            SitBreakMenuCopy.title(
                countdown: "4:00",
                phase: .sitting,
                manualPaused: false,
                microphoneHold: true
            ) == "4:00"
        )
        #expect(
            SitBreakMenuCopy.title(
                countdown: "0:00",
                phase: .activeBreak,
                manualPaused: false,
                microphoneHold: false
            ) == "Break"
        )
    }
}
