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

        XCTAssertEqual(engine.phase, .dimRamp)
    }

    func testPauseAwareIdleStartsDimRamp() {
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        XCTAssertEqual(engine.phase, .approachingLock)

        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)

        XCTAssertEqual(engine.phase, .dimRamp)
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

    func testDimRampBecomesActiveBreakAfter60s() {
        enterDimRamp()
        clock.advance(59)
        engine.tick(now: clock.now)
        XCTAssertEqual(engine.phase, .dimRamp)
        XCTAssertEqual(engine.dimRampProgress(at: clock.now), 59.0 / 60.0, accuracy: 0.001)

        clock.advance(1)
        engine.tick(now: clock.now)
        XCTAssertEqual(engine.phase, .activeBreak)
    }

    func testUnlockRecordsHitOutcome() {
        enterDimRamp()
        clock.advance(60)
        engine.tick(now: clock.now)
        engine.unlock()

        XCTAssertEqual(engine.phase, .idle)
        XCTAssertEqual(engine.lastOutcome, .hit)
    }

    func testSkipRequiresHoldWhenUsingCompleteSkipHold() {
        enterDimRamp()
        engine.beginSkipHold(at: clock.now)
        clock.advance(4)
        XCTAssertFalse(engine.completeSkipHold(at: clock.now))
        XCTAssertEqual(engine.phase, .dimRamp)

        clock.advance(1)
        XCTAssertTrue(engine.completeSkipHold(at: clock.now))
        XCTAssertEqual(engine.phase, .skipped)
        XCTAssertEqual(engine.lastOutcome, .skip)
    }

    func testSkipDirectCallForUIThatAlreadyHeld() {
        enterDimRamp()
        engine.skip()
        XCTAssertEqual(engine.phase, .skipped)
        XCTAssertEqual(engine.lastOutcome, .skip)
    }

    func testDismissBreakDoesNotRecordSkip() {
        enterDimRamp()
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
    }

    func testPresenceKeepsCountingThroughReadingPauses() {
        engine.notePresent(idle: 0, at: clock.now)
        clock.advance(10 * 60)
        engine.notePresent(idle: 45, at: clock.now)
        XCTAssertEqual(engine.phase, .sitting)
        XCTAssertEqual(engine.accumulatedActiveSit, 10 * 60, accuracy: 0.01)
    }

    private func enterDimRamp() {
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        XCTAssertEqual(engine.phase, .dimRamp)
    }
}
