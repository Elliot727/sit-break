import XCTest
@testable import SitBreakCore

final class SitBreakEngineTests: XCTestCase {
    private var clock: ManualClock!
    private var engine: SitBreakEngine!

    override func setUp() {
        super.setUp()
        clock = ManualClock()
        engine = SitBreakEngine(
            settings: SitBreakSettings(
                sitDuration: 30 * 60,
                stepTarget: 150,
                aptResetEnabled: true,
                aptResetDuration: 30
            ),
            clock: clock
        )
    }

    func testStartsIdle() {
        XCTAssertEqual(engine.phase, .idle)
    }

    func testActivityBeginsSitting() {
        engine.noteActivity(at: clock.now)
        XCTAssertEqual(engine.phase, .sitting)
    }

    func testTimerProgressionIntoApproachingWindow() {
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)

        XCTAssertEqual(engine.phase, .approachingLock)
        XCTAssertEqual(engine.accumulatedActiveSit, 25 * 60, accuracy: 0.01)
    }

    func testForceTriggerAtSitDurationPlusGrace() {
        engine.noteActivity(at: clock.now)
        clock.advance(33 * 60)
        engine.tick(now: clock.now)

        XCTAssertEqual(engine.phase, .activeBreak)
    }

    func testPauseAwareIdleStartsBreak() {
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        XCTAssertEqual(engine.phase, .approachingLock)

        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)

        XCTAssertEqual(engine.phase, .activeBreak)
    }

    func testDoesNotTriggerOnShortIdleBeforeApproaching() {
        engine.noteActivity(at: clock.now)
        clock.advance(10 * 60)
        engine.tick(now: clock.now)
        clock.advance(8)
        engine.noteIdle(seconds: 8, at: clock.now)

        XCTAssertEqual(engine.phase, .sitting)
    }

    func testLongIdleDoesNotResetTheSit() {
        engine.noteActivity(at: clock.now)
        clock.advance(10 * 60)
        engine.tick(now: clock.now)
        XCTAssertEqual(engine.phase, .sitting)

        clock.advance(3 * 60 + 1)
        engine.notePresent(idle: 3 * 60 + 1, at: clock.now)

        XCTAssertEqual(engine.phase, .sitting)
        XCTAssertEqual(engine.accumulatedActiveSit, 13 * 60 + 1, accuracy: 0.01)
        XCTAssertNil(engine.lastOutcome)
    }

    func testBreakStaysActiveWithoutAWait() {
        enterBreak()
        clock.advance(60)
        engine.tick(now: clock.now)
        XCTAssertEqual(engine.phase, .activeBreak)
    }

    func testUnlockRecordsHitOutcome() {
        enterBreak()
        engine.unlock()

        XCTAssertEqual(engine.phase, .idle)
        XCTAssertEqual(engine.lastOutcome, .hit)
    }

    func testSkipRequiresHoldWhenUsingCompleteSkipHold() {
        enterBreak()
        engine.beginSkipHold(at: clock.now)
        clock.advance(4)
        XCTAssertFalse(engine.completeSkipHold(at: clock.now))
        XCTAssertEqual(engine.phase, .activeBreak)

        clock.advance(1)
        XCTAssertTrue(engine.completeSkipHold(at: clock.now))
        XCTAssertEqual(engine.phase, .skipped)
        XCTAssertEqual(engine.lastOutcome, .skip)
    }

    func testSkipDirectCallForUIThatAlreadyHeld() {
        enterBreak()
        engine.skip()
        XCTAssertEqual(engine.phase, .skipped)
        XCTAssertEqual(engine.lastOutcome, .skip)
    }

    func testDismissBreakDoesNotRecordSkip() {
        enterBreak()
        engine.dismissBreak()
        XCTAssertEqual(engine.phase, .idle)
        XCTAssertNil(engine.lastOutcome)
    }

    func testIdleTimeDoesNotCountAsActiveSit() {
        engine.noteActivity(at: clock.now)
        clock.advance(10 * 60)
        engine.tick(now: clock.now)

        clock.advance(60)
        engine.noteIdle(seconds: 60, at: clock.now)
        XCTAssertEqual(engine.accumulatedActiveSit, 10 * 60, accuracy: 0.01)
        XCTAssertEqual(engine.phase, .sitting)
        XCTAssertFalse(engine.isCountingSit)
    }

    func testIsCountingSitTracksActivityAndBreak() {
        XCTAssertFalse(engine.isCountingSit)
        engine.noteActivity(at: clock.now)
        XCTAssertTrue(engine.isCountingSit)
        enterBreak()
        XCTAssertFalse(engine.isCountingSit)
    }

    func testPresenceKeepsCountingThroughReadingPauses() {
        engine.notePresent(idle: 0, at: clock.now)
        clock.advance(10 * 60)
        engine.notePresent(idle: 45, at: clock.now)
        XCTAssertEqual(engine.phase, .sitting)
        XCTAssertEqual(engine.accumulatedActiveSit, 10 * 60, accuracy: 0.01)
    }

    private func enterBreak() {
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        XCTAssertEqual(engine.phase, .activeBreak)
    }
}
