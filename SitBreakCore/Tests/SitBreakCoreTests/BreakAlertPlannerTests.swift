import XCTest
@testable import SitBreakCore

final class BreakAlertPlannerTests: XCTestCase {
    func testDueTimeSchedulesOnce() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        let due = now.addingTimeInterval(600)
        XCTAssertEqual(planner.receiveDue(due, stepTarget: 150, now: now), .schedule(due, stepTarget: 150))
        XCTAssertEqual(planner.receiveDue(due.addingTimeInterval(0.4), stepTarget: 150, now: now), .none)
    }

    func testPauseCancelsAFarAlertAndKeepsAnImminentOne() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        let due = now.addingTimeInterval(600)
        _ = planner.receiveDue(due, stepTarget: 150, now: now)
        XCTAssertEqual(planner.receiveDue(nil, stepTarget: 150, now: now), .cancelScheduled)

        _ = planner.receiveDue(now.addingTimeInterval(3), stepTarget: 150, now: now)
        XCTAssertEqual(planner.receiveDue(nil, stepTarget: 150, now: now), .none)
    }

    func testEarlyBreakPostsNowAndOnTimeBreakDoesNotDouble() {
        var early = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        _ = early.receiveDue(now.addingTimeInterval(240), stepTarget: 150, now: now)
        XCTAssertEqual(early.breakStarted(stepTarget: 150, now: now), .deliverNow(stepTarget: 150))
        XCTAssertEqual(early.breakStarted(stepTarget: 150, now: now.addingTimeInterval(2)), .none)

        var onTime = BreakAlertPlanner()
        _ = onTime.receiveDue(now.addingTimeInterval(4), stepTarget: 150, now: now)
        XCTAssertEqual(onTime.breakStarted(stepTarget: 150, now: now), .none)
    }

    func testStaleDueIsIgnoredAndARecentMissStillAlerts() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 10_000)
        XCTAssertEqual(
            planner.receiveDue(now.addingTimeInterval(-20 * 60), stepTarget: 150, now: now),
            .none
        )
        XCTAssertEqual(
            planner.receiveDue(now.addingTimeInterval(-2 * 60), stepTarget: 150, now: now),
            .deliverNow(stepTarget: 150)
        )
    }

    func testRecentDeliverySuppressesASecondBanner() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 5_000)
        planner.suppressDuplicates(since: now)
        XCTAssertEqual(planner.breakStarted(stepTarget: 150, now: now.addingTimeInterval(10)), .none)
        XCTAssertEqual(
            planner.breakStarted(stepTarget: 150, now: now.addingTimeInterval(50)),
            .deliverNow(stepTarget: 150)
        )
    }

    func testGraceLockDoesNotAlertTwiceAndAFinishedSitDoesNotBlockTheNext() {
        var grace = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        let due = now.addingTimeInterval(600)
        _ = grace.receiveDue(due, stepTarget: 150, now: now)
        let late = due.addingTimeInterval(120)
        XCTAssertEqual(grace.breakStarted(stepTarget: 150, now: late), .none)
        XCTAssertEqual(
            grace.breakStarted(stepTarget: 150, now: late.addingTimeInterval(60)),
            .deliverNow(stepTarget: 150)
        )

        var finished = BreakAlertPlanner()
        _ = finished.receiveDue(due, stepTarget: 150, now: now)
        let after = due.addingTimeInterval(20 * 60)
        XCTAssertEqual(finished.receiveDue(nil, stepTarget: 150, now: after), .cancelScheduled)
        XCTAssertEqual(finished.breakStarted(stepTarget: 150, now: after), .deliverNow(stepTarget: 150))
    }
}
