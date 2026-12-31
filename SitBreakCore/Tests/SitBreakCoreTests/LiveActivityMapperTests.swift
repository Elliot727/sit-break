import XCTest
@testable import SitBreakCore

final class LiveActivityMapperTests: XCTestCase {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    func testIdleWithoutAMacSnapshotKeepsARestoredActivity() {
        let snapshot = LiveActivitySnapshot(phase: .idle, macLinkKnown: false)
        XCTAssertEqual(LiveActivityMapper.command(from: snapshot, now: now), .keep)
    }

    func testIdleWithAKnownMacAndNoClockEndsTheActivity() {
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            macStatus: "Idle",
            countdownText: "—",
            macLinkKnown: true
        )
        XCTAssertEqual(LiveActivityMapper.command(from: snapshot, now: now), .end)
    }

    func testSittingUsesTheDueRangeWhenTheClockIsRunning() {
        let end = now.addingTimeInterval(20 * 60)
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            breakDueAt: end,
            sitDuration: 30 * 60,
            macLinkKnown: true
        )
        guard case .show(let content) = LiveActivityMapper.command(from: snapshot, now: now) else {
            return XCTFail("expected sitting content")
        }
        XCTAssertEqual(content.title, "Sitting")
        XCTAssertEqual(content.symbol, "timer")
        XCTAssertTrue(content.countsDown)
        XCTAssertEqual(content.rangeEnd, end)
        XCTAssertEqual(content.rangeStart, end.addingTimeInterval(-30 * 60))
        XCTAssertTrue(content.caption.hasPrefix("Break at "))
    }

    func testPausedSitUsesTheClockTextAndDoesNotTick() {
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            macStatus: "Paused 12:00",
            sitMinutes: 30,
            countdownText: "12:00",
            macLinkKnown: true
        )
        guard case .show(let content) = LiveActivityMapper.command(from: snapshot, now: now) else {
            return XCTFail("expected paused sitting content")
        }
        XCTAssertEqual(content.title, "Sitting")
        XCTAssertEqual(content.value, "12:00")
        XCTAssertEqual(content.caption, "Paused")
        XCTAssertFalse(content.countsDown)
        XCTAssertEqual(content.progress, 0.4, accuracy: 0.0001)
    }

    func testMicrophoneHoldUsesOnHoldCopy() {
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            microphoneInUse: true,
            macStatus: "Microphone in use 5:00",
            sitMinutes: 30,
            countdownText: "5:00",
            macLinkKnown: true
        )
        guard case .show(let content) = LiveActivityMapper.command(from: snapshot, now: now) else {
            return XCTFail("expected hold content")
        }
        XCTAssertEqual(content.title, "On hold")
        XCTAssertEqual(content.symbol, "mic.fill")
        XCTAssertEqual(content.caption, "Paused")
    }

    func testSitClockTextWithoutADueTimeStillShows() {
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            sitMinutes: 30,
            countdownText: "29:37",
            macLinkKnown: true
        )
        guard case .show(let content) = LiveActivityMapper.command(from: snapshot, now: now) else {
            return XCTFail("expected sitting clock")
        }
        XCTAssertEqual(content.title, "Sitting")
        XCTAssertEqual(content.value, "29:37")
        XCTAssertFalse(content.countsDown)
        XCTAssertTrue(content.caption.hasPrefix("Break at "))
    }

    func testWalkingProgress() {
        let snapshot = LiveActivitySnapshot(
            phase: .walking,
            steps: 75,
            stepTarget: 150,
            macLinkKnown: true
        )
        guard case .show(let content) = LiveActivityMapper.command(from: snapshot, now: now) else {
            return XCTFail("expected walking content")
        }
        XCTAssertEqual(content.title, "Walking")
        XCTAssertEqual(content.value, "75")
        XCTAssertEqual(content.caption, "of 150 steps")
        XCTAssertEqual(content.progress, 0.5, accuracy: 0.0001)
        XCTAssertEqual(content.symbol, "figure.walk")
        XCTAssertFalse(content.countsDown)
    }

    func testPostureCountdownRange() {
        let end = now.addingTimeInterval(12)
        let snapshot = LiveActivitySnapshot(
            phase: .aptReset,
            aptSecondsRemaining: 12,
            aptDuration: 30,
            aptDeadline: end,
            macLinkKnown: true
        )
        guard case .show(let content) = LiveActivityMapper.command(from: snapshot, now: now) else {
            return XCTFail("expected posture content")
        }
        XCTAssertEqual(content.title, "Posture reset")
        XCTAssertEqual(content.value, "12")
        XCTAssertEqual(content.caption, "seconds")
        XCTAssertEqual(content.rangeStart, end.addingTimeInterval(-30))
        XCTAssertEqual(content.rangeEnd, end)
        XCTAssertTrue(content.countsDown)
        XCTAssertEqual(content.progress, 12.0 / 30.0, accuracy: 0.0001)
        XCTAssertEqual(content.symbol, "figure.stand")
    }

    func testUnlockingAndDone() {
        let sending = LiveActivitySnapshot(phase: .sending, steps: 150, macLinkKnown: true)
        guard case .show(let unlock) = LiveActivityMapper.command(from: sending, now: now) else {
            return XCTFail("expected unlocking content")
        }
        XCTAssertEqual(unlock.title, "Unlocking")
        XCTAssertEqual(unlock.progress, 1)
        XCTAssertEqual(unlock.symbol, "lock.open")

        let done = LiveActivitySnapshot(phase: .complete, steps: 150, macLinkKnown: true)
        guard case .show(let complete) = LiveActivityMapper.command(from: done, now: now) else {
            return XCTFail("expected done content")
        }
        XCTAssertEqual(complete.title, "Done")
        XCTAssertEqual(complete.caption, "steps walked")
        XCTAssertEqual(complete.symbol, "checkmark")
    }

    func testClockParseRejectsAnEmDash() {
        XCTAssertNil(LiveActivityMapper.seconds(fromClock: "—"))
        XCTAssertEqual(LiveActivityMapper.seconds(fromClock: "29:37"), 29 * 60 + 37)
    }
}
