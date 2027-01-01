import Foundation

/// Closed sit sessions, plus an optional open interval recovered after a crash.
///
/// Follows `DailyTallyStore`: injectable clock and `SitBreakTallyPersistence`.
/// Local only. Sessions older than eight weeks are dropped.
@MainActor
public final class SitSessionStore {
    public static let persistenceKey = "sitbreak.sessions.v1"
    public static let retentionWeeks = 8
    /// A gap larger than this while counting is treated as sleep/lock: close then reopen.
    public static let interruptionGap: TimeInterval = 2

    public let calendar: Calendar
    private let clock: SitBreakClock
    private let persistence: SitBreakTallyPersistence
    private var closed: [SitSession]
    private var openStart: Date?
    private var lastCountedAt: Date?
    private var lastPersistAt: Date?

    public init(
        calendar: Calendar = Calendar(identifier: .gregorian),
        clock: SitBreakClock = SystemClock(),
        persistence: SitBreakTallyPersistence = UserDefaultsTallyPersistence(key: SitSessionStore.persistenceKey)
    ) {
        var calendar = calendar
        if calendar.timeZone.identifier.isEmpty {
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        }
        self.calendar = calendar
        self.clock = clock
        self.persistence = persistence
        let snapshot = (try? Self.decode(persistence.load())) ?? Snapshot()
        closed = snapshot.sessions
        openStart = snapshot.openStart
        lastCountedAt = snapshot.lastCountedAt
        let loaded = Snapshot(sessions: closed, openStart: openStart, lastCountedAt: lastCountedAt)
        resolveAbandonedOpenSession()
        prune(at: clock.now)
        persistIfChanged(from: loaded, now: clock.now, throttleHeartbeat: false)
    }

    public func sessions() -> [SitSession] {
        closed
    }

    /// Closed sessions plus the in-progress interval, clipped at `date`.
    public func sessionsIncludingOpen(at date: Date? = nil) -> [SitSession] {
        let now = date ?? clock.now
        guard let start = openStart, now > start else { return closed }
        return closed + [SitSession(start: start, end: now)]
    }

    public var hasOpenSession: Bool { openStart != nil }

    /// Drive from the Mac tick. `counting` is true only while sit time is accumulating.
    public func note(counting: Bool, at date: Date? = nil) {
        let now = date ?? clock.now
        let before = snapshot
        splitIfInterrupted(at: now)
        if counting {
            if openStart == nil {
                openStart = now
            }
            lastCountedAt = now
        } else {
            closeOpenSession(ending: now)
        }
        prune(at: now)
        persistIfChanged(from: before, now: now, throttleHeartbeat: true)
    }

    /// Quit, sleep, lock, pause, or call hold: close at `date` (or last counted tick).
    public func endOpenSession(at date: Date? = nil) {
        let now = date ?? clock.now
        let before = snapshot
        closeOpenSession(ending: now)
        prune(at: now)
        persistIfChanged(from: before, now: now, throttleHeartbeat: false)
    }

    public func heatmap(in range: Range<Date>) -> SitHeatmapGrid {
        SitHeatmap.averageMinutesGrid(
            sessions: sessionsIncludingOpen(at: min(clock.now, range.upperBound)),
            in: range,
            calendar: calendar
        )
    }

    public func heatmap(weeks: Int = SitSessionStore.retentionWeeks, endingAt date: Date? = nil) -> SitHeatmapGrid {
        let end = date ?? clock.now
        let start = calendar.date(byAdding: .weekOfYear, value: -weeks, to: end)
            ?? end.addingTimeInterval(TimeInterval(-weeks * 7 * 24 * 60 * 60))
        return heatmap(in: start..<end)
    }

    public func worstSlots(limit: Int, in range: Range<Date>) -> [SitHourSlot] {
        SitHeatmap.worstSlots(in: heatmap(in: range), limit: limit)
    }

    private func splitIfInterrupted(at now: Date) {
        guard let last = lastCountedAt else { return }
        guard now.timeIntervalSince(last) > Self.interruptionGap else { return }
        closeOpenSession(ending: last)
    }

    private func resolveAbandonedOpenSession() {
        guard let start = openStart else { return }
        if let last = lastCountedAt, last > start {
            append(SitSession(start: start, end: last))
        }
        openStart = nil
        lastCountedAt = nil
    }

    private func closeOpenSession(ending end: Date) {
        defer {
            openStart = nil
            lastCountedAt = nil
        }
        guard let start = openStart, end > start else { return }
        append(SitSession(start: start, end: end))
    }

    private func append(_ session: SitSession) {
        guard session.duration > 0 else { return }
        closed.append(session)
    }

    private func prune(at now: Date) {
        let cutoff = calendar.date(byAdding: .weekOfYear, value: -Self.retentionWeeks, to: now)
            ?? now.addingTimeInterval(TimeInterval(-Self.retentionWeeks * 7 * 24 * 60 * 60))
        closed.removeAll { $0.end <= cutoff }
    }

    private var snapshot: Snapshot {
        Snapshot(sessions: closed, openStart: openStart, lastCountedAt: lastCountedAt)
    }

    private func persistIfChanged(from before: Snapshot, now: Date, throttleHeartbeat: Bool) {
        let after = snapshot
        guard before != after else { return }
        let onlyHeartbeat =
            before.sessions == after.sessions
            && before.openStart == after.openStart
            && before.lastCountedAt != after.lastCountedAt
        if throttleHeartbeat, onlyHeartbeat, let lastPersistAt, now.timeIntervalSince(lastPersistAt) < 1 {
            return
        }
        lastPersistAt = now
        if let data = try? JSONEncoder().encode(after) {
            try? persistence.save(data)
        }
    }

    private static func decode(_ data: Data?) -> Snapshot? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(Snapshot.self, from: data)
    }

    private struct Snapshot: Codable, Equatable {
        var sessions: [SitSession] = []
        var openStart: Date?
        var lastCountedAt: Date?
    }
}
