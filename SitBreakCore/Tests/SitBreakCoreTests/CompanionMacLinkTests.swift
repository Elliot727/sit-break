import Testing
@testable import SitBreakCore

@Suite
struct CompanionMacLinkTests {
    @Test func idleKeepsTheLiveCaption() {
        #expect(
            CompanionMacLink.label(phase: .idle, connectionLabel: "Mac idle") == "Mac idle"
        )
    }

    @Test(arguments: [
        "Mac connected",
        "Unlock sent",
        "Connecting…",
        "Bluetooth off",
        "Bluetooth access denied",
        "Unlock not sent",
        "Pair with your Mac",
        "Update Sit Break on all devices",
    ])
    func walkKeepsKnownLinkCaptions(_ label: String) {
        #expect(CompanionMacLink.label(phase: .walking, connectionLabel: label) == label)
        #expect(CompanionMacLink.label(phase: .aptReset, connectionLabel: label) == label)
        #expect(CompanionMacLink.label(phase: .sending, connectionLabel: label) == label)
    }

    @Test func walkRewritesADroppedLink() {
        #expect(
            CompanionMacLink.label(phase: .walking, connectionLabel: "Mac out of range")
                == "Mac disconnected. Still counting."
        )
    }

    @Test func countdownTakesTheClockToken() {
        #expect(CompanionMacLink.countdownText(from: nil) == "—")
        #expect(CompanionMacLink.countdownText(from: "Idle") == "—")
        #expect(CompanionMacLink.countdownText(from: "Sitting 29:37") == "29:37")
        #expect(CompanionMacLink.countdownText(from: "Microphone in use 5:00") == "5:00")
    }

    @Test func todayLinePluralizes() {
        #expect(CompanionMacLink.todayLine(breaks: 1, steps: 1) == "1 break · 1 step")
        #expect(CompanionMacLink.todayLine(breaks: 2, steps: 150) == "2 breaks · 150 steps")
    }
}
