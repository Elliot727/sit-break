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

    @Test func corruptPersistenceStartsEmpty() throws {
        let clock = ManualClock(now: try date(2026, 12, 26, 9, 0))
        let persistence = InMemoryTallyPersistence(data: Data("not-json".utf8))
        let store = DailyTallyStore(clock: clock, persistence: persistence)
        #expect(store.todayHits == 0)
        #expect(store.todaySkips == 0)
        store.recordHit(on: try date(2026, 12, 26, 18, 0))
        #expect(store.tally().hits == 1)
        #expect(store.todayCounts().skipped == 0)
        store.recordSkip(on: try date(2026, 12, 26, 19, 0))
        #expect(store.todaySkips == 1)
        var counts = DayCounts(hits: 2, skips: 3)
        counts.skipped = 4
        #expect(counts.skips == 4)
    }

    @Test func userDefaultsAndFilePersistence() throws {
        let clock = ManualClock(now: try date(2026, 12, 27, 8, 0))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let suite = "sitbreak.tests.tally.ud"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        let ud = UserDefaultsTallyPersistence(key: "tally", defaults: defaults)
        let first = DailyTallyStore(calendar: calendar, clock: clock, persistence: ud)
        first.recordHit()
        let restored = DailyTallyStore(calendar: calendar, clock: clock, persistence: ud)
        #expect(restored.todayHits == 1)

        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("sitbreak-tally-\(UUID().uuidString)")
            .appendingPathComponent("tally.json")
        let file = FileTallyPersistence(url: url)
        let written = DailyTallyStore(calendar: calendar, clock: clock, persistence: file)
        written.recordSkip()
        let fromFile = DailyTallyStore(calendar: calendar, clock: clock, persistence: file)
        #expect(fromFile.todaySkips == 1)
        let missing = FileTallyPersistence(
            url: FileManager.default.temporaryDirectory
                .appendingPathComponent("sitbreak-missing-\(UUID().uuidString)/tally.json")
        )
        #expect(try missing.load() == nil)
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
