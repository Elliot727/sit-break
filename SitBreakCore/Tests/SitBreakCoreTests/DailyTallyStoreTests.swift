import Foundation
import Testing
@testable import SitBreakCore

@MainActor
@Suite
struct DailyTallyStoreTests {
    @Test func skipAndHitLoggingArePerCalendarDay() throws {
        let clock = ManualClock(now: try date(2026, 12, 26, 9, 0))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let persistence = InMemoryTallyPersistence()
        let store = DailyTallyStore(calendar: calendar, clock: clock, persistence: persistence)

        store.recordHit()
        store.recordHit()
        store.recordSkip()

        #expect(store.todayHits == 2)
        #expect(store.todaySkips == 1)

        clock.advance(24 * 60 * 60)
        #expect(store.todayHits == 0)
        #expect(store.todaySkips == 0)
        #expect(store.counts(on: try date(2026, 12, 26, 9, 0)).hits == 2)

        store.recordSkip()
        #expect(store.todaySkips == 1)
        #expect(store.todayHits == 0)
    }

    @Test func persistenceRoundTrip() throws {
        let clock = ManualClock(now: try date(2026, 12, 26, 18, 0))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let persistence = InMemoryTallyPersistence()
        let first = DailyTallyStore(calendar: calendar, clock: clock, persistence: persistence)
        first.recordSkip()
        first.recordHit()

        let restored = DailyTallyStore(calendar: calendar, clock: clock, persistence: persistence)
        #expect(restored.todayHits == 1)
        #expect(restored.todaySkips == 1)
        #expect(throws: Never.self) {
            _ = try first.encoded()
        }
    }

    @Test func engineSkipThenTally() {
        let clock = ManualClock()
        let engine = SitBreakEngine(clock: clock)
        let store = DailyTallyStore(clock: clock, persistence: InMemoryTallyPersistence())

        engine.noteActivity(at: clock.now)
        clock.advance(25 * 60)
        engine.tick(now: clock.now)
        clock.advance(5)
        engine.noteIdle(seconds: 5, at: clock.now)
        engine.skip()

        if engine.lastOutcome == .skip {
            store.recordSkip()
        }
        #expect(store.todaySkips == 1)
        #expect(store.todayHits == 0)
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) throws -> Date {
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        comps.hour = h
        comps.minute = min
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return try #require(calendar.date(from: comps))
    }
}
