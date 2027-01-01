import XCTest
@testable import SitBreakCore

final class SitHeatmapTests: XCTestCase {
    func testSplitsAcrossHourAndMidnight() {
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
        XCTAssertEqual(grid[tuesday - 1, 23], 15, accuracy: 0.001)
        XCTAssertEqual(grid[wednesday - 1, 0], 20, accuracy: 0.001)
        XCTAssertEqual(grid[tuesday - 1, 22], 0)
    }

    func testAverageDividesByWeekdayOccurrencesInRange() {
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

        XCTAssertEqual(calendar.component(.weekday, from: mondayA.start), 2)
        XCTAssertEqual(grid[1, 9], 20, accuracy: 0.001)
    }

    func testWorstSlotsAreHighestAverages() {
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

        XCTAssertEqual(worst.count, 2)
        XCTAssertEqual(worst[0].weekday, 2)
        XCTAssertEqual(worst[0].hour, 9)
        XCTAssertEqual(worst[0].averageMinutes, 40, accuracy: 0.001)
        XCTAssertEqual(worst[1].weekday, 3)
        XCTAssertEqual(worst[1].hour, 14)
    }

    func testSpringForwardDoesNotInventTheSkippedHour() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.locale = Locale(identifier: "en_US_POSIX")

        let start = date(2026, 3, 8, 1, 30, calendar: calendar)
        let end = date(2026, 3, 8, 3, 15, calendar: calendar)
        XCTAssertEqual(end.timeIntervalSince(start), 45 * 60, accuracy: 1)

        let rangeStart = date(2026, 3, 8, 0, 0, calendar: calendar)
        let rangeEnd = date(2026, 3, 9, 0, 0, calendar: calendar)
        let grid = SitHeatmap.averageMinutesGrid(
            sessions: [SitSession(start: start, end: end)],
            in: rangeStart..<rangeEnd,
            calendar: calendar
        )

        XCTAssertEqual(grid[0, 1], 30, accuracy: 0.01)
        XCTAssertEqual(grid[0, 2], 0, accuracy: 0.01)
        XCTAssertEqual(grid[0, 3], 15, accuracy: 0.01)
    }

    func testFallBackCountsBothOccurrencesOfTheRepeatedHour() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        calendar.locale = Locale(identifier: "en_US_POSIX")

        let start = date(2026, 11, 1, 0, 45, calendar: calendar)
        let end = date(2026, 11, 1, 2, 10, calendar: calendar)
        XCTAssertEqual(end.timeIntervalSince(start), 145 * 60, accuracy: 1)

        let rangeStart = date(2026, 11, 1, 0, 0, calendar: calendar)
        let rangeEnd = date(2026, 11, 2, 0, 0, calendar: calendar)
        let grid = SitHeatmap.averageMinutesGrid(
            sessions: [SitSession(start: start, end: end)],
            in: rangeStart..<rangeEnd,
            calendar: calendar
        )

        XCTAssertEqual(grid[0, 0], 15, accuracy: 0.01)
        XCTAssertEqual(grid[0, 1], 120, accuracy: 0.01)
        XCTAssertEqual(grid[0, 2], 10, accuracy: 0.01)
    }

    func testFallBackHourBoundaryVisitsOneOClockTwice() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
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
        XCTAssertEqual(oneOClockSlices, 2)
        XCTAssertEqual(oneOClockWall, 2 * 3600, accuracy: 1)
    }

    func testEmptyRangeIsEmptyGrid() {
        let calendar = utc
        let instant = date(2026, 1, 1, 0, 0, calendar: calendar)
        let grid = SitHeatmap.averageMinutesGrid(
            sessions: [],
            in: instant..<instant,
            calendar: calendar
        )
        XCTAssertEqual(grid, .empty)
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
}
