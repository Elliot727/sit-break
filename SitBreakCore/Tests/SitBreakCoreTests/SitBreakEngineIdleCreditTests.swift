import Foundation
import Testing
@testable import SitBreakCore

@MainActor
@Suite("Sit engine idle credit")
struct SitBreakEngineIdleCreditTests {
    @Test func longPresentIdleResetsTheSit() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(12 * 60)
        engine.tick(now: clock.now)
        #expect(engine.phase == .sitting)
        clock.advance(10 * 60)
        engine.notePresent(idle: 10 * 60, at: clock.now)
        #expect(engine.phase == .idle)
        #expect(engine.accumulatedActiveSit == 0)
        #expect(engine.lastOutcome == nil)
        #expect(!engine.isCountingSit)
    }

    @Test func longNoteIdleResetsTheSit() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(12 * 60)
        engine.tick(now: clock.now)
        clock.advance(10 * 60)
        engine.noteIdle(seconds: 10 * 60, at: clock.now)
        #expect(engine.phase == .idle)
        #expect(engine.accumulatedActiveSit == 0)
        #expect(engine.lastOutcome == nil)
    }

    @Test func idleShortOfTheThresholdKeepsTheSit() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(12 * 60)
        engine.tick(now: clock.now)
        clock.advance(10 * 60 - 1)
        engine.notePresent(idle: 10 * 60 - 1, at: clock.now)
        #expect(engine.phase == .sitting)
        #expect(abs(engine.accumulatedActiveSit - (22 * 60 - 1)) < 0.01)
    }

    @Test func customThresholdResetsEarlier() {
        let clock = ManualClock()
        let engine = SitBreakEngine(
            settings: SitBreakSettings(idleCreditThreshold: 5 * 60),
            clock: clock
        )
        engine.noteActivity(at: clock.now)
        clock.advance(8 * 60)
        engine.tick(now: clock.now)
        clock.advance(5 * 60)
        engine.notePresent(idle: 5 * 60, at: clock.now)
        #expect(engine.phase == .idle)
        #expect(engine.accumulatedActiveSit == 0)
    }

    @Test func activeBreakIgnoresLongIdle() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        #expect(engine.phase == .activeBreak)
        clock.advance(10 * 60)
        engine.noteIdle(seconds: 10 * 60, at: clock.now)
        engine.notePresent(idle: 10 * 60, at: clock.now)
        engine.tick(now: clock.now)
        #expect(engine.phase == .activeBreak)
        #expect(engine.lastOutcome == nil)
    }

    @Test func lunchIdleInApproachingWindowResetsInsteadOfLocking() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        #expect(engine.phase == .approachingLock)
        clock.advance(10 * 60)
        engine.notePresent(idle: 10 * 60, at: clock.now)
        #expect(engine.phase == .idle)
        #expect(engine.accumulatedActiveSit == 0)
    }

    @Test func shortApproachingIdleStillStartsTheBreak() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        #expect(engine.phase == .activeBreak)
    }

    @Test func activityAfterIdleCreditStartsAFreshSit() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(12 * 60)
        engine.tick(now: clock.now)
        clock.advance(10 * 60)
        engine.notePresent(idle: 10 * 60, at: clock.now)
        engine.noteActivity(at: clock.now)
        #expect(engine.phase == .sitting)
        #expect(engine.accumulatedActiveSit == 0)
        #expect(engine.isCountingSit)
    }
}
