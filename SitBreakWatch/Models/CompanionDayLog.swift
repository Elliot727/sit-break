import Foundation

/// Breaks and steps this watch finished today. The phone keeps its own copy.
@MainActor
final class CompanionDayLog {
    private let defaults: UserDefaults
    private let key = "sitbreak.watch.day.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    func today(now: Date = Date(), calendar: Calendar = .current) -> (breaks: Int, steps: Int) {
        let stored = load()
        guard stored.day == Self.dayKey(now, calendar: calendar) else { return (0, 0) }
        return (stored.breaks, stored.steps)
    }

    func record(steps: Int, now: Date = Date(), calendar: Calendar = .current) {
        let day = Self.dayKey(now, calendar: calendar)
        var stored = load()
        if stored.day != day {
            stored = Stored(day: day, breaks: 0, steps: 0)
        }
        stored.breaks += 1
        stored.steps += max(0, steps)
        if let data = try? JSONEncoder().encode(stored) {
            defaults.set(data, forKey: key)
        }
    }

    private func load() -> Stored {
        guard let data = defaults.data(forKey: key),
              let stored = try? JSONDecoder().decode(Stored.self, from: data) else {
            return Stored(day: "", breaks: 0, steps: 0)
        }
        return stored
    }

    private static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    private struct Stored: Codable {
        var day: String
        var breaks: Int
        var steps: Int
    }
}
