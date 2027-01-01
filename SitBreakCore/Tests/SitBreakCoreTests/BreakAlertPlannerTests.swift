import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct BreakAlertPlannerTests {
    @Test func nilDueWithNothingScheduledIsIdle() {
        var planner = BreakAlertPlanner()
        let idle = planner.receiveDue(nil, stepTarget: 150, now: Date(timeIntervalSince1970: 1))
        #expect(idle == .none)
    }

    @Test func dueTimeSchedulesOnce() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        let due = now.addingTimeInterval(600)
        let scheduled = planner.receiveDue(due, stepTarget: 150, now: now)
        #expect(scheduled == .schedule(due, stepTarget: 150))
        let ignored = planner.receiveDue(due.addingTimeInterval(0.4), stepTarget: 150, now: now)
        #expect(ignored == .none)
    }

    @Test func pauseCancelsAFarAlertAndKeepsAnImminentOne() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        let due = now.addingTimeInterval(600)
        _ = planner.receiveDue(due, stepTarget: 150, now: now)
        let cancelFar = planner.receiveDue(nil, stepTarget: 150, now: now)
        #expect(cancelFar == .cancelScheduled)

        _ = planner.receiveDue(now.addingTimeInterval(3), stepTarget: 150, now: now)
        let keepImminent = planner.receiveDue(nil, stepTarget: 150, now: now)
        #expect(keepImminent == .none)
    }

    @Test func earlyBreakPostsNowAndOnTimeBreakDoesNotDouble() {
        var early = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        _ = early.receiveDue(now.addingTimeInterval(240), stepTarget: 150, now: now)
        let earlyNow = early.breakStarted(stepTarget: 150, now: now)
        #expect(earlyNow == .deliverNow(stepTarget: 150))
        let earlyRepeat = early.breakStarted(stepTarget: 150, now: now.addingTimeInterval(2))
        #expect(earlyRepeat == .none)

        var onTime = BreakAlertPlanner()
        _ = onTime.receiveDue(now.addingTimeInterval(4), stepTarget: 150, now: now)
        let onTimeStart = onTime.breakStarted(stepTarget: 150, now: now)
        #expect(onTimeStart == .none)
    }

    @Test func staleDueIsIgnoredAndARecentMissStillAlerts() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 10_000)
        let stale = planner.receiveDue(now.addingTimeInterval(-20 * 60), stepTarget: 150, now: now)
        #expect(stale == .none)
        let recentMiss = planner.receiveDue(now.addingTimeInterval(-2 * 60), stepTarget: 150, now: now)
        #expect(recentMiss == .deliverNow(stepTarget: 150))
    }

    @Test func recentDeliverySuppressesASecondBanner() {
        var planner = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 5_000)
        planner.suppressDuplicates(since: now)
        let suppressed = planner.breakStarted(stepTarget: 150, now: now.addingTimeInterval(10))
        #expect(suppressed == .none)
        let later = planner.breakStarted(stepTarget: 150, now: now.addingTimeInterval(50))
        #expect(later == .deliverNow(stepTarget: 150))
    }

    @Test func graceLockDoesNotAlertTwiceAndAFinishedSitDoesNotBlockTheNext() {
        var grace = BreakAlertPlanner()
        let now = Date(timeIntervalSince1970: 1_000)
        let due = now.addingTimeInterval(600)
        _ = grace.receiveDue(due, stepTarget: 150, now: now)
        let late = due.addingTimeInterval(120)
        let graceLate = grace.breakStarted(stepTarget: 150, now: late)
        #expect(graceLate == .none)
        let graceNext = grace.breakStarted(stepTarget: 150, now: late.addingTimeInterval(60))
        #expect(graceNext == .deliverNow(stepTarget: 150))

        var finished = BreakAlertPlanner()
        _ = finished.receiveDue(due, stepTarget: 150, now: now)
        let after = due.addingTimeInterval(20 * 60)
        let cancelled = finished.receiveDue(nil, stepTarget: 150, now: after)
        #expect(cancelled == .cancelScheduled)
        let nextSit = finished.breakStarted(stepTarget: 150, now: after)
        #expect(nextSit == .deliverNow(stepTarget: 150))
    }
}
