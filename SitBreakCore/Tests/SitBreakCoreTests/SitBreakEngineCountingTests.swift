import Foundation
import Testing
@testable import SitBreakCore

@MainActor
@Suite("Sit engine counting")
struct SitBreakEngineCountingTests {
    @Test func idleStopsCountingSit() {
        let clock = ManualClock()
        let engine = SitBreakEngine(
            settings: SitBreakSettings(
                sitDuration: 30 * 60,
                stepTarget: 150,
                aptResetEnabled: true,
                aptResetDuration: 30
            ),
            clock: clock
        )
        engine.noteActivity(at: clock.now)
        clock.advance(10 * 60)
        engine.tick(now: clock.now)
        clock.advance(60)
        engine.noteIdle(seconds: 60, at: clock.now)
        #expect(abs(engine.accumulatedActiveSit - 10 * 60) <= 0.01)
        #expect(engine.phase == .sitting)
        #expect(!engine.isCountingSit)
    }

    @Test func isCountingSitTracksActivityAndBreak() {
        let clock = ManualClock()
        let engine = SitBreakEngine(
            settings: SitBreakSettings(
                sitDuration: 30 * 60,
                stepTarget: 150,
                aptResetEnabled: true,
                aptResetDuration: 30
            ),
            clock: clock
        )
        #expect(!engine.isCountingSit)
        engine.noteActivity(at: clock.now)
        #expect(engine.isCountingSit)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        #expect(engine.phase == .activeBreak)
        #expect(!engine.isCountingSit)
    }
}
