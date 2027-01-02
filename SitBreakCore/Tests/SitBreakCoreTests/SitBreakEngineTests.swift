import Foundation
import Testing
@testable import SitBreakCore

@MainActor
@Suite
struct SitBreakEngineTests {
    @Test func startsIdle() {
        let harness = EngineHarness()
        #expect(harness.engine.phase == .idle)
    }

    @Test func activityBeginsSitting() {
        let harness = EngineHarness()
        harness.engine.noteActivity(at: harness.clock.now)
        #expect(harness.engine.phase == .sitting)
    }

    @Test func timerProgressionIntoApproachingWindow() {
        let harness = EngineHarness()
        harness.engine.noteActivity(at: harness.clock.now)
        harness.clock.advance(25 * 60)
        harness.engine.tick(now: harness.clock.now)

        #expect(harness.engine.phase == .approachingLock)
        #expect(abs(harness.engine.accumulatedActiveSit - 25 * 60) < 0.01)
    }

    @Test func forceTriggerAtSitDurationPlusGrace() {
        let harness = EngineHarness()
        harness.engine.noteActivity(at: harness.clock.now)
        harness.clock.advance(33 * 60)
        harness.engine.tick(now: harness.clock.now)

        #expect(harness.engine.phase == .activeBreak)
    }

    @Test func pauseAwareIdleStartsBreak() {
        let harness = EngineHarness()
        harness.engine.noteActivity(at: harness.clock.now)
        harness.clock.advance(25 * 60)
        harness.engine.tick(now: harness.clock.now)
        #expect(harness.engine.phase == .approachingLock)

        harness.clock.advance(5)
        harness.engine.noteIdle(seconds: 5, at: harness.clock.now)

        #expect(harness.engine.phase == .activeBreak)
    }

    @Test func doesNotTriggerOnShortIdleBeforeApproaching() {
        let harness = EngineHarness()
        harness.engine.noteActivity(at: harness.clock.now)
        harness.clock.advance(10 * 60)
        harness.engine.tick(now: harness.clock.now)
        harness.clock.advance(8)
        harness.engine.noteIdle(seconds: 8, at: harness.clock.now)

        #expect(harness.engine.phase == .sitting)
    }

    @Test func readingPauseBelowIdleCreditKeepsTheSit() {
        let harness = EngineHarness()
        harness.engine.noteActivity(at: harness.clock.now)
        harness.clock.advance(10 * 60)
        harness.engine.tick(now: harness.clock.now)
        #expect(harness.engine.phase == .sitting)

        harness.clock.advance(3 * 60 + 1)
        harness.engine.notePresent(idle: 3 * 60 + 1, at: harness.clock.now)

        #expect(harness.engine.phase == .sitting)
        #expect(abs(harness.engine.accumulatedActiveSit - (13 * 60 + 1)) < 0.01)
        #expect(harness.engine.lastOutcome == nil)
    }

    @Test func breakStaysActiveWithoutAWait() {
        let harness = EngineHarness()
        harness.enterBreak()
        harness.clock.advance(60)
        harness.engine.tick(now: harness.clock.now)
        #expect(harness.engine.phase == .activeBreak)
    }

    @Test func unlockRecordsHitOutcome() {
        let harness = EngineHarness()
        harness.enterBreak()
        harness.engine.unlock()

        #expect(harness.engine.phase == .idle)
        #expect(harness.engine.lastOutcome == .hit)
    }

    @Test func skipRequiresHoldWhenUsingCompleteSkipHold() {
        let harness = EngineHarness()
        harness.enterBreak()
        harness.engine.beginSkipHold(at: harness.clock.now)
        harness.clock.advance(4)
        #expect(!harness.engine.completeSkipHold(at: harness.clock.now))
        #expect(harness.engine.phase == .activeBreak)

        harness.clock.advance(1)
        #expect(harness.engine.completeSkipHold(at: harness.clock.now))
        #expect(harness.engine.phase == .skipped)
        #expect(harness.engine.lastOutcome == .skip)
    }

    @Test func skipDirectCallForUIThatAlreadyHeld() {
        let harness = EngineHarness()
        harness.enterBreak()
        harness.engine.skip()
        #expect(harness.engine.phase == .skipped)
        #expect(harness.engine.lastOutcome == .skip)
    }

    @Test func dismissBreakDoesNotRecordSkip() {
        let harness = EngineHarness()
        harness.enterBreak()
        harness.engine.dismissBreak()
        #expect(harness.engine.phase == .idle)
        #expect(harness.engine.lastOutcome == nil)
    }

    @Test func idleTimeDoesNotCountAsActiveSit() {
        let harness = EngineHarness()
        harness.engine.noteActivity(at: harness.clock.now)
        harness.clock.advance(10 * 60)
        harness.engine.tick(now: harness.clock.now)

        harness.clock.advance(60)
        harness.engine.noteIdle(seconds: 60, at: harness.clock.now)
        #expect(abs(harness.engine.accumulatedActiveSit - 10 * 60) < 0.01)
        #expect(harness.engine.phase == .sitting)
    }

    @Test func presenceKeepsCountingThroughReadingPauses() {
        let harness = EngineHarness()
        harness.engine.notePresent(idle: 0, at: harness.clock.now)
        harness.clock.advance(10 * 60)
        harness.engine.notePresent(idle: 45, at: harness.clock.now)
        #expect(harness.engine.phase == .sitting)
        #expect(abs(harness.engine.accumulatedActiveSit - 10 * 60) < 0.01)
    }

    @Test func resetSitTimerClearsApproachingWindow() {
        let harness = EngineHarness()
        harness.engine.noteActivity(at: harness.clock.now)
        harness.clock.advance(25 * 60)
        harness.engine.tick(now: harness.clock.now)
        #expect(harness.engine.phase == .approachingLock)

        harness.engine.resetSitTimer(at: harness.clock.now)
        #expect(harness.engine.phase == .sitting)
        #expect(harness.engine.accumulatedActiveSit == 0)
        #expect(harness.engine.isCountingSit)

        harness.clock.advance(60)
        harness.engine.tick(now: harness.clock.now)
        #expect(harness.engine.phase == .sitting)
        #expect(abs(harness.engine.accumulatedActiveSit - 60) < 0.01)
    }

    @Test func resetSitTimerDoesNotDismissAnActiveBreak() {
        let harness = EngineHarness()
        harness.enterBreak()
        harness.engine.resetSitTimer(at: harness.clock.now)
        #expect(harness.engine.phase == .activeBreak)
        #expect(harness.engine.lastOutcome == nil)
    }

    @Test func resetSitTimerIsNoOpWhileIdle() {
        let harness = EngineHarness()
        harness.engine.resetSitTimer(at: harness.clock.now)
        #expect(harness.engine.phase == .idle)
        #expect(harness.engine.accumulatedActiveSit == 0)
    }
}

/// Per-test fixtures. Classes stay on this isolation; they are not stored on the suite.
@MainActor
private struct EngineHarness {
    let clock: ManualClock
    let engine: SitBreakEngine

    init() {
        let clock = ManualClock()
        self.clock = clock
        self.engine = SitBreakEngine(
            settings: SitBreakSettings(
                sitDuration: 30 * 60,
                stepTarget: 150,
                aptResetEnabled: true,
                aptResetDuration: 30
            ),
            clock: clock
        )
    }

    func enterBreak() {
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        #expect(engine.phase == .activeBreak)
    }
}
