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

    @Test func countedLunchIdleDoesNotLockWhenItCrossesApproaching() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(20 * 60)
        engine.tick(now: clock.now)
        #expect(engine.phase == .sitting)

        for second in 1...Int(10 * 60) {
            clock.advance(1)
            let idle = TimeInterval(second)
            let readyForBreak =
                engine.phase == .approachingLock && idle >= engine.timing.idleTriggerMin
            if !readyForBreak {
                engine.notePresent(idle: idle, at: clock.now)
            } else {
                engine.noteIdle(seconds: idle, at: clock.now)
            }
            engine.tick(now: clock.now)
            #expect(engine.phase != .activeBreak)
        }

        #expect(engine.phase == .idle)
        #expect(engine.accumulatedActiveSit == 0)
        #expect(engine.lastOutcome == nil)
    }

    @Test func graceDoesNotLockDuringLunchIdle() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(24 * 60)
        engine.tick(now: clock.now)
        clock.advance(9 * 60)
        engine.notePresent(idle: 9 * 60, at: clock.now)
        #expect(engine.phase != .activeBreak)
        #expect(engine.lastOutcome == nil)
        clock.advance(60)
        engine.notePresent(idle: 10 * 60, at: clock.now)
        #expect(engine.phase == .idle)
        #expect(engine.accumulatedActiveSit == 0)
    }

    @Test func lunchIdleDoesNotArmMicrophoneHold() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        #expect(engine.phase == .approachingLock)
        #expect(engine.wouldStartBreak(adding: 1, idle: 5))
        #expect(!engine.wouldStartBreak(adding: 1, idle: 2 * 60))
        #expect(!engine.wouldStartBreak(adding: 1, idle: 10 * 60))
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
