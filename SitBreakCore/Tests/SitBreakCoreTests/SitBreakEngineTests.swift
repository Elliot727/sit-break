import Testing
@testable import SitBreakCore

@MainActor
@Suite
struct SitBreakEngineTests {
    private let clock: ManualClock
    private let engine: SitBreakEngine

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

    @Test func startsIdle() {
        #expect(engine.phase == .idle)
    }

    @Test func activityBeginsSitting() {
        engine.noteActivity(at: clock.now)
        #expect(engine.phase == .sitting)
    }

    @Test func timerProgressionIntoApproachingWindow() {
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)

        #expect(engine.phase == .approachingLock)
        #expect(abs(engine.accumulatedActiveSit - 25 * 60) < 0.01)
    }

    @Test func forceTriggerAtSitDurationPlusGrace() {
        engine.noteActivity(at: clock.now)
        clock.advance(33 * 60)
        engine.tick(now: clock.now)

        #expect(engine.phase == .activeBreak)
    }

    @Test func pauseAwareIdleStartsBreak() {
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        #expect(engine.phase == .approachingLock)

        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)

        #expect(engine.phase == .activeBreak)
    }

    @Test func doesNotTriggerOnShortIdleBeforeApproaching() {
        engine.noteActivity(at: clock.now)
        clock.advance(10 * 60)
        engine.tick(now: clock.now)
        clock.advance(8)
        engine.noteIdle(seconds: 8, at: clock.now)

        #expect(engine.phase == .sitting)
    }

    @Test func longIdleDoesNotResetTheSit() {
        engine.noteActivity(at: clock.now)
        clock.advance(10 * 60)
        engine.tick(now: clock.now)
        #expect(engine.phase == .sitting)

        clock.advance(3 * 60 + 1)
        engine.notePresent(idle: 3 * 60 + 1, at: clock.now)

        #expect(engine.phase == .sitting)
        #expect(abs(engine.accumulatedActiveSit - (13 * 60 + 1)) < 0.01)
        #expect(engine.lastOutcome == nil)
    }

    @Test func breakStaysActiveWithoutAWait() {
        enterBreak()
        clock.advance(60)
        engine.tick(now: clock.now)
        #expect(engine.phase == .activeBreak)
    }

    @Test func unlockRecordsHitOutcome() {
        enterBreak()
        engine.unlock()

        #expect(engine.phase == .idle)
        #expect(engine.lastOutcome == .hit)
    }

    @Test func skipRequiresHoldWhenUsingCompleteSkipHold() {
        enterBreak()
        engine.beginSkipHold(at: clock.now)
        clock.advance(4)
        #expect(!engine.completeSkipHold(at: clock.now))
        #expect(engine.phase == .activeBreak)

        clock.advance(1)
        #expect(engine.completeSkipHold(at: clock.now))
        #expect(engine.phase == .skipped)
        #expect(engine.lastOutcome == .skip)
    }

    @Test func skipDirectCallForUIThatAlreadyHeld() {
        enterBreak()
        engine.skip()
        #expect(engine.phase == .skipped)
        #expect(engine.lastOutcome == .skip)
    }

    @Test func dismissBreakDoesNotRecordSkip() {
        enterBreak()
        engine.dismissBreak()
        #expect(engine.phase == .idle)
        #expect(engine.lastOutcome == nil)
    }

    @Test func idleTimeDoesNotCountAsActiveSit() {
        engine.noteActivity(at: clock.now)
        clock.advance(10 * 60)
        engine.tick(now: clock.now)

        clock.advance(60)
        engine.noteIdle(seconds: 60, at: clock.now)
        #expect(abs(engine.accumulatedActiveSit - 10 * 60) < 0.01)
        #expect(engine.phase == .sitting)
    }

    @Test func presenceKeepsCountingThroughReadingPauses() {
        engine.notePresent(idle: 0, at: clock.now)
        clock.advance(10 * 60)
        engine.notePresent(idle: 45, at: clock.now)
        #expect(engine.phase == .sitting)
        #expect(abs(engine.accumulatedActiveSit - 10 * 60) < 0.01)
    }

    private func enterBreak() {
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        #expect(engine.phase == .activeBreak)
    }
}
