import Foundation
import Testing
@testable import SitBreakCore

@MainActor
@Suite("Sit session store")
struct SitSessionStoreTests {
    @Test func recordsClosedActiveSit() throws {
        let clock = ManualClock(now: date(2026, 12, 1, 9, 0, calendar: utc))
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: InMemoryTallyPersistence())

        countSit(store, clock: clock, for: 10 * 60)
        store.note(counting: false)

        let session = try #require(store.sessions().first)
        #expect(store.sessions().count == 1)
        #expect(abs(session.duration - 10 * 60) <= 0.01)
        #expect(!store.hasOpenSession)
    }

    @Test func idleStopsRecordingWithoutABreak() throws {
        let clock = ManualClock(now: date(2026, 12, 1, 9, 0, calendar: utc))
        let engine = SitBreakEngine(clock: clock)
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: InMemoryTallyPersistence())

        engine.noteActivity(at: clock.now)
        countSit(store, clock: clock, for: 9 * 60, engine: engine)
        #expect(engine.isCountingSit)

        engine.noteIdle(seconds: 60, at: clock.now)
        store.note(counting: engine.isCountingSit)

        #expect(!engine.isCountingSit)
        let session = try #require(store.sessions().first)
        #expect(store.sessions().count == 1)
        #expect(abs(session.duration - 9 * 60) <= 0.01)
    }

    @Test func breakEndsTheOpenSession() throws {
        let clock = ManualClock(now: date(2026, 12, 1, 9, 0, calendar: utc))
        let engine = SitBreakEngine(
            settings: SitBreakSettings(sitDuration: 30 * 60, stepTarget: 150, aptResetEnabled: true, aptResetDuration: 30),
            clock: clock
        )
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: InMemoryTallyPersistence())

        engine.noteActivity(at: clock.now)
        countSit(store, clock: clock, for: 33 * 60, engine: engine)

        #expect(engine.phase == .activeBreak)
        #expect(!engine.isCountingSit)
        let session = try #require(store.sessions().first)
        #expect(store.sessions().count == 1)
        #expect(abs(session.duration - 33 * 60) <= 0.01)
    }

    @Test func sleepGapClosesThenReopens() throws {
        let clock = ManualClock(now: date(2026, 12, 1, 9, 0, calendar: utc))
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: InMemoryTallyPersistence())

        countSit(store, clock: clock, for: 5 * 60)
        clock.advance(8 * 60)
        store.note(counting: true)

        let session = try #require(store.sessions().first)
        #expect(store.sessions().count == 1)
        #expect(abs(session.duration - 5 * 60) <= 0.01)
        #expect(store.hasOpenSession)
        #expect(store.sessionsIncludingOpen().count == 1)
    }

    @Test func crashDropsOpenSessionWithoutAHeartbeat() {
        let clock = ManualClock(now: date(2026, 12, 1, 9, 0, calendar: utc))
        let persistence = InMemoryTallyPersistence()
        let first = SitSessionStore(calendar: utc, clock: clock, persistence: persistence)
        first.note(counting: true)
        #expect(first.hasOpenSession)

        let restored = SitSessionStore(calendar: utc, clock: clock, persistence: persistence)
        #expect(restored.sessions().isEmpty)
        #expect(!restored.hasOpenSession)
    }

    @Test func crashClosesAtLastCountedTick() throws {
        let clock = ManualClock(now: date(2026, 12, 1, 9, 0, calendar: utc))
        let persistence = InMemoryTallyPersistence()
        let first = SitSessionStore(calendar: utc, clock: clock, persistence: persistence)
        countSit(first, clock: clock, for: 12 * 60)

        let restored = SitSessionStore(calendar: utc, clock: clock, persistence: persistence)
        #expect(!restored.hasOpenSession)
        let session = try #require(restored.sessions().first)
        #expect(restored.sessions().count == 1)
        #expect(abs(session.duration - 12 * 60) <= 0.01)
    }

    @Test func quitClosesTheOpenSession() throws {
        let clock = ManualClock(now: date(2026, 12, 1, 9, 0, calendar: utc))
        let persistence = InMemoryTallyPersistence()
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: persistence)
        countSit(store, clock: clock, for: 4 * 60)
        store.endOpenSession()

        let restored = SitSessionStore(calendar: utc, clock: clock, persistence: persistence)
        let session = try #require(restored.sessions().first)
        #expect(restored.sessions().count == 1)
        #expect(abs(session.duration - 4 * 60) <= 0.01)
    }

    @Test func prunesSessionsOlderThanEightWeeks() {
        let clock = ManualClock(now: date(2026, 1, 1, 12, 0, calendar: utc))
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: InMemoryTallyPersistence())

        countSit(store, clock: clock, for: 30 * 60)
        store.note(counting: false)
        #expect(store.sessions().count == 1)

        clock.advance(TimeInterval(9 * 7 * 24 * 60 * 60))
        store.note(counting: false)
        #expect(store.sessions().isEmpty)
    }

    @Test func keepsSessionsInsideEightWeeks() {
        let clock = ManualClock(now: date(2026, 1, 1, 12, 0, calendar: utc))
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: InMemoryTallyPersistence())

        countSit(store, clock: clock, for: 15 * 60)
        store.note(counting: false)

        clock.advance(TimeInterval(7 * 7 * 24 * 60 * 60))
        countSit(store, clock: clock, for: 60)
        store.note(counting: false)

        #expect(store.sessions().count == 2)
    }

    @Test func persistenceRoundTrip() {
        let clock = ManualClock(now: date(2026, 12, 1, 14, 0, calendar: utc))
        let persistence = InMemoryTallyPersistence()
        let first = SitSessionStore(calendar: utc, clock: clock, persistence: persistence)
        countSit(first, clock: clock, for: 20 * 60)
        first.note(counting: false)

        let restored = SitSessionStore(calendar: utc, clock: clock, persistence: persistence)
        #expect(restored.sessions() == first.sessions())
        #expect(restored.sessions().count == 1)
    }

    @Test func heatmapIncludesOpenSession() {
        let clock = ManualClock(now: date(2026, 1, 5, 9, 0, calendar: utc))
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: InMemoryTallyPersistence())
        countSit(store, clock: clock, for: 20 * 60)
        let start = date(2026, 1, 5, 0, 0, calendar: utc)
        let end = date(2026, 1, 6, 0, 0, calendar: utc)
        let grid = store.heatmap(in: start..<end)
        #expect(abs(grid[1, 9] - 20) <= 0.001)
    }

    @Test func zeroLengthNoteDoesNotCreateASession() {
        let clock = ManualClock(now: date(2026, 12, 1, 9, 0, calendar: utc))
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: InMemoryTallyPersistence())
        store.note(counting: true)
        store.note(counting: false)
        #expect(store.sessions().isEmpty)
    }

    @Test func pauseHourThenSitUsesLaterCivilHour() throws {
        let wall = ManualClock(now: date(2026, 12, 1, 9, 15, calendar: utc))
        let engineClock = ManualClock(now: wall.now)
        let engine = SitBreakEngine(clock: engineClock)
        let store = SitSessionStore(calendar: utc, clock: wall, persistence: InMemoryTallyPersistence())

        engine.noteActivity(at: engineClock.now)
        countSit(store, clock: wall, for: 10 * 60, other: engineClock, engine: engine)
        store.note(counting: false, at: wall.now)
        wall.advance(60 * 60)

        engine.noteActivity(at: engineClock.now)
        countSit(store, clock: wall, for: 5 * 60, other: engineClock, engine: engine)
        store.note(counting: false, at: wall.now)

        let sessions = store.sessions()
        #expect(sessions.count == 2)
        let first = try #require(sessions.first)
        let second = try #require(sessions.dropFirst().first)
        #expect(utc.component(.hour, from: first.start) == 9)
        #expect(utc.component(.hour, from: second.start) == 10)
        #expect(utc.component(.hour, from: second.end) == 10)
        #expect(
            abs(engineClock.now.timeIntervalSince(date(2026, 12, 1, 9, 30, calendar: utc))) <= 0.01
        )
    }

    @Test func idleNotesDoNotPersistUnchangedSnapshot() {
        let clock = ManualClock(now: date(2026, 12, 1, 9, 0, calendar: utc))
        let persistence = CountingTallyPersistence()
        let store = SitSessionStore(calendar: utc, clock: clock, persistence: persistence)
        let afterInit = persistence.saveCount

        store.note(counting: false)
        store.note(counting: false)
        #expect(persistence.saveCount == afterInit)

        store.note(counting: true)
        #expect(persistence.saveCount == afterInit + 1)

        clock.advance(0.1)
        store.note(counting: true)
        #expect(persistence.saveCount == afterInit + 1)

        clock.advance(1)
        store.note(counting: false)
        let afterClose = persistence.saveCount
        #expect(afterClose == afterInit + 2)

        store.note(counting: false)
        store.note(counting: false)
        store.endOpenSession()
        #expect(persistence.saveCount == afterClose)
    }
}

/// Heartbeat at 1s so a sitting stretch is not treated as sleep (`interruptionGap` is 2s).
@MainActor
private func countSit(
    _ store: SitSessionStore,
    clock: ManualClock,
    for duration: TimeInterval,
    other: ManualClock? = nil,
    engine: SitBreakEngine? = nil
) {
    store.note(counting: true, at: clock.now)
    var remaining = duration
    while remaining > 0 {
        let dt = min(1, remaining)
        clock.advance(dt)
        other?.advance(dt)
        engine?.tick(now: other?.now ?? clock.now)
        store.note(counting: engine?.isCountingSit ?? true, at: clock.now)
        remaining -= dt
    }
}

private var utc: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(secondsFromGMT: 0)!
    calendar.locale = Locale(identifier: "en_US_POSIX")
    return calendar
}

private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int, _ min: Int, calendar: Calendar) -> Date {
    var comps = DateComponents()
    comps.year = y
    comps.month = m
    comps.day = d
    comps.hour = h
    comps.minute = min
    return calendar.date(from: comps)!
}

private final class CountingTallyPersistence: SitBreakTallyPersistence {
    var data: Data?
    var saveCount = 0

    func load() throws -> Data? { data }

    func save(_ data: Data) throws {
        saveCount += 1
        self.data = data
    }
}
