import Foundation
import Testing
@testable import SitBreakCore

@MainActor
@Suite
struct SitBreakEngineBreakStartTests {
    @Test func sittingDoesNotStartOnAShortIdle() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(10 * 60)
        engine.tick(now: clock.now)
        #expect(!engine.wouldStartBreak(adding: 1, idle: 8))
        #expect(engine.secondsUntilApproaching == 15 * 60)
    }

    @Test func approachingIdleStartsTheBreak() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        #expect(engine.phase == .approachingLock)
        #expect(engine.wouldStartBreak(adding: 1, idle: 5))
        #expect(!engine.wouldStartBreak(adding: 1, idle: 4))
        #expect(!engine.wouldStartBreak(adding: 1, idle: 30))
    }

    @Test func graceLockStartsEvenWithoutIdle() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(32 * 60)
        engine.tick(now: clock.now)
        #expect(engine.phase == .sitting || engine.phase == .approachingLock)
        #expect(engine.wouldStartBreak(adding: 60, idle: 0))
        #expect(engine.secondsUntilForcedTrigger <= 60)
    }

    @Test func sittingCrossesIntoApproachingWhileIdle() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(24 * 60 + 50)
        engine.tick(now: clock.now)
        #expect(engine.phase == .sitting)
        #expect(engine.wouldStartBreak(adding: 15, idle: 5))
        #expect(!engine.wouldStartBreak(adding: 15, idle: 0))
    }

    @Test func idleAndActiveBreakNeverWouldStart() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        #expect(!engine.wouldStartBreak(adding: 100, idle: 30))
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        #expect(engine.phase == .activeBreak)
        #expect(!engine.wouldStartBreak(adding: 1, idle: 30))
        engine.unlock()
        #expect(engine.phase == .idle)
        #expect(engine.lastOutcome == .hit)
    }

    @Test func skipHoldCancelAndNoOpSkip() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.beginSkipHold(at: clock.now)
        #expect(!engine.completeSkipHold(at: clock.now))
        engine.skip()
        #expect(engine.phase == .idle)
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        engine.beginSkipHold(at: clock.now)
        engine.cancelSkipHold()
        clock.advance(5)
        #expect(!engine.completeSkipHold(at: clock.now))
        #expect(engine.phase == .activeBreak)
    }
}
