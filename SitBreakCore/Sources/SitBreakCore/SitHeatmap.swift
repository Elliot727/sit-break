import Foundation

/// Average sitting minutes for one weekday/hour cell.
public struct SitHourSlot: Equatable, Sendable {
    /// `Calendar` weekday: 1 = Sunday … 7 = Saturday in Gregorian.
    public var weekday: Int
    public var hour: Int
    public var averageMinutes: Double

    public init(weekday: Int, hour: Int, averageMinutes: Double) {
        self.weekday = weekday
        self.hour = hour
        self.averageMinutes = averageMinutes
    }

    /// Index into `SitHeatmapGrid.averageMinutes` (Sunday = 0).
    public var weekdayIndex: Int { weekday - 1 }
}

/// 7×24 average sitting minutes. Weekday 0 is Sunday (Gregorian `weekday - 1`).
public struct SitHeatmapGrid: Equatable, Sendable {
    public static let weekdayCount = 7
    public static let hourCount = 24

    public let averageMinutes: [[Double]]

    public init(averageMinutes: [[Double]]) {
        var grid = Array(
            repeating: Array(repeating: 0.0, count: Self.hourCount),
            count: Self.weekdayCount
        )
        for weekday in 0..<min(Self.weekdayCount, averageMinutes.count) {
            for hour in 0..<min(Self.hourCount, averageMinutes[weekday].count) {
                grid[weekday][hour] = averageMinutes[weekday][hour]
            }
        }
        self.averageMinutes = grid
    }

    public static let empty = SitHeatmapGrid(averageMinutes: [])

    public subscript(weekdayIndex: Int, hour: Int) -> Double {
        guard weekdayIndex >= 0, weekdayIndex < Self.weekdayCount,
              hour >= 0, hour < Self.hourCount
        else { return 0 }
        return averageMinutes[weekdayIndex][hour]
    }
}

/// Pure bucketing for sit sessions. Inject a `Calendar` so DST can be tested.
public enum SitHeatmap {
    public static func averageMinutesGrid(
        sessions: [SitSession],
        in range: Range<Date>,
        calendar: Calendar
    ) -> SitHeatmapGrid {
        guard range.lowerBound < range.upperBound else { return .empty }

        var totals = Array(
            repeating: Array(repeating: 0.0, count: SitHeatmapGrid.hourCount),
            count: SitHeatmapGrid.weekdayCount
        )
        var occurrences = Array(
            repeating: Array(repeating: 0, count: SitHeatmapGrid.hourCount),
            count: SitHeatmapGrid.weekdayCount
        )

        var countedHours: Set<String> = []
        var cursor = range.lowerBound
        while cursor < range.upperBound {
            let weekdayIndex = calendar.component(.weekday, from: cursor) - 1
            let hour = calendar.component(.hour, from: cursor)
            let sliceEnd = min(nextHourBoundary(after: cursor, calendar: calendar), range.upperBound)
            if weekdayIndex >= 0, weekdayIndex < SitHeatmapGrid.weekdayCount,
               hour >= 0, hour < SitHeatmapGrid.hourCount
            {
                let day = calendar.dateComponents([.year, .month, .day], from: cursor)
                let key = "\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)-\(hour)"
                if countedHours.insert(key).inserted {
                    occurrences[weekdayIndex][hour] += 1
                }
            }
            if sliceEnd <= cursor { break }
            cursor = sliceEnd
        }

        for session in sessions {
            let start = max(session.start, range.lowerBound)
            let end = min(session.end, range.upperBound)
            guard end > start else { continue }
            var t = start
            while t < end {
                let weekdayIndex = calendar.component(.weekday, from: t) - 1
                let hour = calendar.component(.hour, from: t)
                let sliceEnd = min(nextHourBoundary(after: t, calendar: calendar), end)
                if weekdayIndex >= 0, weekdayIndex < SitHeatmapGrid.weekdayCount,
                   hour >= 0, hour < SitHeatmapGrid.hourCount,
                   sliceEnd > t
                {
                    totals[weekdayIndex][hour] += sliceEnd.timeIntervalSince(t) / 60
                }
                if sliceEnd <= t { break }
                t = sliceEnd
            }
        }

        var averages = Array(
            repeating: Array(repeating: 0.0, count: SitHeatmapGrid.hourCount),
            count: SitHeatmapGrid.weekdayCount
        )
        for weekday in 0..<SitHeatmapGrid.weekdayCount {
            for hour in 0..<SitHeatmapGrid.hourCount {
                let count = occurrences[weekday][hour]
                averages[weekday][hour] = count == 0 ? 0 : totals[weekday][hour] / Double(count)
            }
        }
        return SitHeatmapGrid(averageMinutes: averages)
    }

    public static func worstSlots(in grid: SitHeatmapGrid, limit: Int) -> [SitHourSlot] {
        guard limit > 0 else { return [] }
        var slots: [SitHourSlot] = []
        slots.reserveCapacity(SitHeatmapGrid.weekdayCount * SitHeatmapGrid.hourCount)
        for weekdayIndex in 0..<SitHeatmapGrid.weekdayCount {
            for hour in 0..<SitHeatmapGrid.hourCount {
                let minutes = grid[weekdayIndex, hour]
                guard minutes > 0 else { continue }
                slots.append(
                    SitHourSlot(
                        weekday: weekdayIndex + 1,
                        hour: hour,
                        averageMinutes: minutes
                    )
                )
            }
        }
        slots.sort { lhs, rhs in
            if lhs.averageMinutes != rhs.averageMinutes {
                return lhs.averageMinutes > rhs.averageMinutes
            }
            if lhs.weekday != rhs.weekday {
                return lhs.weekday < rhs.weekday
            }
            return lhs.hour < rhs.hour
        }
        return Array(slots.prefix(limit))
    }

    /// Next local hour start after `date`.
    ///
    /// Uses wall-clock search so a spring-forward skip is not stuffed into the previous
    /// hour, and a fall-back repeat yields two 60-minute slices that share hour 1.
    public static func nextHourBoundary(after date: Date, calendar: Calendar) -> Date {
        let startHour = calendar.component(.hour, from: date)
        let plusHour = date.addingTimeInterval(3600)
        if calendar.component(.hour, from: plusHour) == startHour {
            return plusHour
        }
        var low: TimeInterval = 0
        var high: TimeInterval = 3600
        for _ in 0..<48 {
            let mid = (low + high) / 2
            let probe = date.addingTimeInterval(mid)
            if calendar.component(.hour, from: probe) == startHour {
                low = mid
            } else {
                high = mid
            }
        }
        return date.addingTimeInterval(high)
    }
}
