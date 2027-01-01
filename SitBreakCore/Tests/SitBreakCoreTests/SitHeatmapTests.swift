import Foundation
import Testing
@testable import SitBreakCore

@Suite("Sit heatmap")
struct SitHeatmapTests {
    @Test func splitsAcrossHourAndMidnight() {
        let calendar = utc
        let start = date(2026, 12, 1, 23, 45, calendar: calendar)
        let end = date(2026, 12, 2, 0, 20, calendar: calendar)
        let sessions = [SitSession(start: start, end: end)]
        let rangeStart = date(2026, 12, 1, 0, 0, calendar: calendar)
        let rangeEnd = date(2026, 12, 3, 0, 0, calendar: calendar)

        let grid = SitHeatmap.averageMinutesGrid(
            sessions: sessions,
            in: rangeStart..<rangeEnd,
            calendar: calendar
        )

        let tuesday = 3
        let wednesday = 4
        #expect(abs(grid[tuesday - 1, 23] - 15) <= 0.001)
        #expect(abs(grid[wednesday - 1, 0] - 20) <= 0.001)
        #expect(grid[tuesday - 1, 22] == 0)
    }

    @Test func averageDividesByWeekdayOccurrencesInRange() {
        let calendar = utc
        let mondayA = SitSession(
            start: date(2026, 1, 5, 9, 0, calendar: calendar),
            end: date(2026, 1, 5, 9, 30, calendar: calendar)
        )
        let mondayB = SitSession(
            start: date(2026, 1, 12, 9, 0, calendar: calendar),
            end: date(2026, 1, 12, 9, 10, calendar: calendar)
        )
        let rangeStart = date(2026, 1, 5, 0, 0, calendar: calendar)
        let rangeEnd = date(2026, 1, 19, 0, 0, calendar: calendar)

        let grid = SitHeatmap.averageMinutesGrid(
            sessions: [mondayA, mondayB],
            in: rangeStart..<rangeEnd,
            calendar: calendar
        )

        #expect(calendar.component(.weekday, from: mondayA.start) == 2)
        #expect(abs(grid[1, 9] - 20) <= 0.001)
    }

    @Test func worstSlotsAreHighestAverages() {
        let calendar = utc
        let sessions = [
            SitSession(
                start: date(2026, 1, 5, 9, 0, calendar: calendar),
                end: date(2026, 1, 5, 9, 40, calendar: calendar)
            ),
            SitSession(
                start: date(2026, 1, 6, 14, 0, calendar: calendar),
                end: date(2026, 1, 6, 14, 10, calendar: calendar)
            ),
        ]
        let rangeStart = date(2026, 1, 5, 0, 0, calendar: calendar)
        let rangeEnd = date(2026, 1, 12, 0, 0, calendar: calendar)
        let grid = SitHeatmap.averageMinutesGrid(sessions: sessions, in: rangeStart..<rangeEnd, calendar: calendar)
        let worst = SitHeatmap.worstSlots(in: grid, limit: 2)

        #expect(worst.count == 2)
        #expect(worst[0].weekday == 2)
        #expect(worst[0].hour == 9)
        #expect(abs(worst[0].averageMinutes - 40) <= 0.001)
        #expect(worst[1].weekday == 3)
        #expect(worst[1].hour == 14)
    }

    @Test func springForwardDoesNotInventTheSkippedHour() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        calendar.locale = Locale(identifier: "en_US_POSIX")

        let start = date(2026, 3, 8, 1, 30, calendar: calendar)
        let end = date(2026, 3, 8, 3, 15, calendar: calendar)
        #expect(abs(end.timeIntervalSince(start) - 45 * 60) <= 1)

        let rangeStart = date(2026, 3, 8, 0, 0, calendar: calendar)
        let rangeEnd = date(2026, 3, 9, 0, 0, calendar: calendar)
        let grid = SitHeatmap.averageMinutesGrid(
            sessions: [SitSession(start: start, end: end)],
            in: rangeStart..<rangeEnd,
            calendar: calendar
        )

        #expect(abs(grid[0, 1] - 30) <= 0.01)
        #expect(abs(grid[0, 2] - 0) <= 0.01)
        #expect(abs(grid[0, 3] - 15) <= 0.01)
    }

    @Test func fallBackCountsBothOccurrencesOfTheRepeatedHour() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        calendar.locale = Locale(identifier: "en_US_POSIX")

        let start = date(2026, 11, 1, 0, 45, calendar: calendar)
        let end = date(2026, 11, 1, 2, 10, calendar: calendar)
        #expect(abs(end.timeIntervalSince(start) - 145 * 60) <= 1)

        let rangeStart = date(2026, 11, 1, 0, 0, calendar: calendar)
        let rangeEnd = date(2026, 11, 2, 0, 0, calendar: calendar)
        let grid = SitHeatmap.averageMinutesGrid(
            sessions: [SitSession(start: start, end: end)],
            in: rangeStart..<rangeEnd,
            calendar: calendar
        )

        #expect(abs(grid[0, 0] - 15) <= 0.01)
        #expect(abs(grid[0, 1] - 120) <= 0.01)
        #expect(abs(grid[0, 2] - 10) <= 0.01)
    }

    @Test func fallBackHourBoundaryVisitsOneOClockTwice() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "America/Los_Angeles"))
        calendar.locale = Locale(identifier: "en_US_POSIX")

        var cursor = date(2026, 11, 1, 0, 0, calendar: calendar)
        let end = date(2026, 11, 2, 0, 0, calendar: calendar)
        var oneOClockSlices = 0
        var oneOClockWall: TimeInterval = 0
        while cursor < end {
            let next = min(SitHeatmap.nextHourBoundary(after: cursor, calendar: calendar), end)
            if calendar.component(.hour, from: cursor) == 1 {
                oneOClockSlices += 1
                oneOClockWall += next.timeIntervalSince(cursor)
            }
            if next <= cursor { break }
            cursor = next
        }
        #expect(oneOClockSlices == 2)
        #expect(abs(oneOClockWall - 2 * 3600) <= 1)
    }

    @Test func emptyRangeIsEmptyGrid() {
        let calendar = utc
        let instant = date(2026, 1, 1, 0, 0, calendar: calendar)
        let grid = SitHeatmap.averageMinutesGrid(
            sessions: [],
            in: instant..<instant,
            calendar: calendar
        )
        #expect(grid == .empty)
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
