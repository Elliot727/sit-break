import Foundation

/// Persistence for `DailyTallyStore`. File, UserDefaults, or in-memory.
@MainActor
public protocol SitBreakTallyPersistence: AnyObject {
    func load() throws -> Data?
    func save(_ data: Data) throws
}

@MainActor
public final class InMemoryTallyPersistence: SitBreakTallyPersistence {
    public var data: Data?

    public init(data: Data? = nil) {
        self.data = data
    }

    public func load() throws -> Data? { data }

    public func save(_ data: Data) throws {
        self.data = data
    }
}

/// UserDefaults-backed store. Safe to use from the Mac and Watch apps.
@MainActor
public final class UserDefaultsTallyPersistence: SitBreakTallyPersistence {
    public let key: String
    private let defaults: UserDefaults

    public init(key: String = "sitbreak.tally.v1", defaults: UserDefaults = .standard) {
        self.key = key
        self.defaults = defaults
    }

    public func load() throws -> Data? {
        defaults.data(forKey: key)
    }

    public func save(_ data: Data) throws {
        defaults.set(data, forKey: key)
    }
}

/// File-backed store. Pass a URL in the app sandbox (Application Support).
@MainActor
public final class FileTallyPersistence: SitBreakTallyPersistence {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    public func load() throws -> Data? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try Data(contentsOf: url)
    }

    public func save(_ data: Data) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try data.write(to: url, options: .atomic)
    }
}

public struct DayCounts: Codable, Equatable, Sendable {
    public var hits: Int
    public var skips: Int

    public init(hits: Int = 0, skips: Int = 0) {
        self.hits = hits
        self.skips = skips
    }

    /// Alias used by the Mac menu-bar UI (`DailyTally.skipped`).
    public var skipped: Int {
        get { skips }
        set { skips = newValue }
    }
}

public typealias DailyTally = DayCounts

/// Breaks completed vs skipped, keyed by calendar day.
@MainActor
public final class DailyTallyStore {
    public let calendar: Calendar
    private let clock: SitBreakClock
    private let persistence: SitBreakTallyPersistence
    private var days: [String: DayCounts]

    public init(
        calendar: Calendar = Calendar(identifier: .gregorian),
        clock: SitBreakClock = SystemClock(),
        persistence: SitBreakTallyPersistence = UserDefaultsTallyPersistence()
    ) {
        var calendar = calendar
        if calendar.timeZone.identifier.isEmpty {
            calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        }
        self.calendar = calendar
        self.clock = clock
        self.persistence = persistence
        self.days = (try? Self.decode(persistence.load())) ?? [:]
    }

    public func recordHit(at date: Date? = nil) {
        mutate(at: date) { $0.hits += 1 }
    }

    public func recordHit(on date: Date, calendar _: Calendar? = nil) {
        recordHit(at: date)
    }

    public func recordSkip(at date: Date? = nil) {
        mutate(at: date) { $0.skips += 1 }
    }

    public func recordSkip(on date: Date, calendar _: Calendar? = nil) {
        recordSkip(at: date)
    }

    public func tally(at date: Date? = nil) -> DayCounts {
        todayCounts(at: date)
    }

    public func todayCounts(at date: Date? = nil) -> DayCounts {
        days[dayKey(date ?? clock.now)] ?? DayCounts()
    }

    public var todayHits: Int { todayCounts().hits }
    public var todaySkips: Int { todayCounts().skips }

    public func counts(on date: Date) -> DayCounts {
        days[dayKey(date)] ?? DayCounts()
    }

    /// Codable snapshot for file/UserDefaults round-trips.
    public func encoded() throws -> Data {
        try JSONEncoder().encode(days)
    }

    private func mutate(at date: Date?, _ body: (inout DayCounts) -> Void) {
        let key = dayKey(date ?? clock.now)
        var counts = days[key] ?? DayCounts()
        body(&counts)
        days[key] = counts
        if let data = try? encoded() {
            try? persistence.save(data)
        }
    }

    private func dayKey(_ date: Date) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        let y = comps.year ?? 0
        let m = comps.month ?? 0
        let d = comps.day ?? 0
        return String(format: "%04d-%02d-%02d", y, m, d)
    }

    private static func decode(_ data: Data?) -> [String: DayCounts] {
        guard let data else { return [:] }
        return (try? JSONDecoder().decode([String: DayCounts].self, from: data)) ?? [:]
    }
}
