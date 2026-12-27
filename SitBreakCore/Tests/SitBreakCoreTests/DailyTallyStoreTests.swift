import XCTest
@testable import SitBreakCore

final class DailyTallyStoreTests: XCTestCase {
    func testSkipAndHitLoggingArePerCalendarDay() {
        let clock = ManualClock(now: date(2026, 12, 26, 9, 0))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let persistence = InMemoryTallyPersistence()
        let store = DailyTallyStore(calendar: calendar, clock: clock, persistence: persistence)

        store.recordHit()
        store.recordHit()
        store.recordSkip()

        XCTAssertEqual(store.todayHits, 2)
        XCTAssertEqual(store.todaySkips, 1)

        clock.advance(24 * 60 * 60)
        XCTAssertEqual(store.todayHits, 0)
        XCTAssertEqual(store.todaySkips, 0)
        XCTAssertEqual(store.counts(on: date(2026, 12, 26, 9, 0)).hits, 2)

        store.recordSkip()
        XCTAssertEqual(store.todaySkips, 1)
        XCTAssertEqual(store.todayHits, 0)
    }

    func testPersistenceRoundTrip() throws {
        let clock = ManualClock(now: date(2026, 12, 26, 18, 0))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let persistence = InMemoryTallyPersistence()
        let first = DailyTallyStore(calendar: calendar, clock: clock, persistence: persistence)
        first.recordSkip()
        first.recordHit()

        let restored = DailyTallyStore(calendar: calendar, clock: clock, persistence: persistence)
        XCTAssertEqual(restored.todayHits, 1)
        XCTAssertEqual(restored.todaySkips, 1)
        XCTAssertNotNil(try first.encoded())
    }

    func testEngineSkipThenTally() {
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
        XCTAssertEqual(store.todaySkips, 1)
        XCTAssertEqual(store.todayHits, 0)
    }

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int) -> Date {
        var comps = DateComponents()
        comps.year = y
        comps.month = m
        comps.day = d
        comps.hour = h
        comps.minute = min
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar.date(from: comps)!
    }
}
