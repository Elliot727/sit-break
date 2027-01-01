import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct BreakAlertPlannerTests {
    @Test func dueTimeSchedulesOnce() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        let due = now.addingTimeInterval(600)
        #expect(planner.receiveDue(due, stepTarget: 150, now: now) == .schedule(due, stepTarget: 150))
        #expect(planner.receiveDue(due.addingTimeInterval(0.4), stepTarget: 150, now: now) == .none)
    }

    @Test func pauseCancelsAFarAlertAndKeepsAnImminentOne() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        let due = now.addingTimeInterval(600)
        _ = planner.receiveDue(due, stepTarget: 150, now: now)
        #expect(planner.receiveDue(nil, stepTarget: 150, now: now) == .cancelScheduled)

        _ = planner.receiveDue(now.addingTimeInterval(3), stepTarget: 150, now: now)
        #expect(planner.receiveDue(nil, stepTarget: 150, now: now) == .none)
    }

    @Test func earlyBreakPostsNowAndOnTimeBreakDoesNotDouble() {
        var early = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        _ = early.receiveDue(now.addingTimeInterval(240), stepTarget: 150, now: now)
        #expect(early.breakStarted(stepTarget: 150, now: now) == .deliverNow(stepTarget: 150))
        #expect(early.breakStarted(stepTarget: 150, now: now.addingTimeInterval(2)) == .none)

        var onTime = BreakAlertPlanner()
        _ = onTime.receiveDue(now.addingTimeInterval(4), stepTarget: 150, now: now)
        #expect(onTime.breakStarted(stepTarget: 150, now: now) == .none)
    }

    @Test func staleDueIsIgnoredAndARecentMissStillAlerts() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 10_000)
        #expect(planner.receiveDue(now.addingTimeInterval(-20 * 60), stepTarget: 150, now: now) == .none)
        #expect(
            planner.receiveDue(now.addingTimeInterval(-2 * 60), stepTarget: 150, now: now)
                == .deliverNow(stepTarget: 150)
        )
    }

    @Test func recentDeliverySuppressesASecondBanner() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 5_000)
        planner.suppressDuplicates(since: now)
        #expect(planner.breakStarted(stepTarget: 150, now: now.addingTimeInterval(10)) == .none)
        #expect(
            planner.breakStarted(stepTarget: 150, now: now.addingTimeInterval(50))
                == .deliverNow(stepTarget: 150)
        )
    }

    @Test func graceLockDoesNotAlertTwiceAndAFinishedSitDoesNotBlockTheNext() {
        var grace = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        let due = now.addingTimeInterval(600)
        _ = grace.receiveDue(due, stepTarget: 150, now: now)
        let late = due.addingTimeInterval(120)
        #expect(grace.breakStarted(stepTarget: 150, now: late) == .none)
        #expect(
            grace.breakStarted(stepTarget: 150, now: late.addingTimeInterval(60))
                == .deliverNow(stepTarget: 150)
        )

        var finished = BreakAlertPlanner()
        _ = finished.receiveDue(due, stepTarget: 150, now: now)
        let after = due.addingTimeInterval(20 * 60)
        #expect(finished.receiveDue(nil, stepTarget: 150, now: after) == .cancelScheduled)
        #expect(finished.breakStarted(stepTarget: 150, now: after) == .deliverNow(stepTarget: 150))
    }
}
