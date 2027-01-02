import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct AwayTrackerTests {
    private let t0 = Date(timeIntervalSince1970: 1_700_000_000)

    @Test func firstBeginStopsAccruingAndKeepsEarliestTimestamp() {
        var tracker = AwayTracker()
        #expect(tracker.began(.screenLock, at: t0) == .stopAccruing)
        #expect(tracker.isAway)
        #expect(tracker.awaySince == t0)
        #expect(tracker.began(.systemSleep, at: t0.addingTimeInterval(2)) == .none)
        #expect(tracker.awaySince == t0)
        #expect(tracker.reasons == [.screenLock, .systemSleep])
    }

    @Test func endingOneOfSeveralReasonsStaysAway() {
        var tracker = AwayTracker()
        _ = tracker.began(.screenLock, at: t0)
        _ = tracker.began(.systemSleep, at: t0)
        #expect(
            tracker.ended(.systemSleep, at: t0.addingTimeInterval(60), breakActive: false) == .none
        )
        #expect(tracker.isAway)
        #expect(tracker.awaySince == t0)
    }

    @Test func shortAwayResumesSit() {
        var tracker = AwayTracker()
        _ = tracker.began(.displaySleep, at: t0)
        let back = t0.addingTimeInterval(2 * 60)
        #expect(tracker.ended(.displaySleep, at: back, breakActive: false) == .resumeSit)
        #expect(!tracker.isAway)
        #expect(tracker.awaySince == nil)
    }

    @Test func tenMinutesResetsSitTimer() {
        var tracker = AwayTracker()
        _ = tracker.began(.systemSleep, at: t0)
        let back = t0.addingTimeInterval(AwayTracker.resetThreshold)
        #expect(tracker.ended(.systemSleep, at: back, breakActive: false) == .resetSitTimer)
    }

    @Test func justUnderThresholdDoesNotReset() {
        var tracker = AwayTracker()
        _ = tracker.began(.sessionInactive, at: t0)
        let back = t0.addingTimeInterval(AwayTracker.resetThreshold - 0.001)
        #expect(tracker.ended(.sessionInactive, at: back, breakActive: false) == .resumeSit)
    }

    @Test func longAwayDurationUsesFirstBeginAcrossNestedReasons() {
        var tracker = AwayTracker()
        _ = tracker.began(.screenLock, at: t0)
        _ = tracker.began(.systemSleep, at: t0.addingTimeInterval(5))
        _ = tracker.ended(.systemSleep, at: t0.addingTimeInterval(9 * 60), breakActive: false)
        let back = t0.addingTimeInterval(15 * 60)
        #expect(tracker.ended(.screenLock, at: back, breakActive: false) == .resetSitTimer)
    }

    @Test func shortBreakAwayRestoresBreak() {
        var tracker = AwayTracker()
        _ = tracker.began(.systemSleep, at: t0)
        let back = t0.addingTimeInterval(2 * 60)
        #expect(tracker.ended(.systemSleep, at: back, breakActive: true) == .restoreBreak)
    }

    @Test func longBreakAwayCreditsBreak() {
        var tracker = AwayTracker()
        _ = tracker.began(.screenLock, at: t0)
        let back = t0.addingTimeInterval(15 * 60)
        #expect(tracker.ended(.screenLock, at: back, breakActive: true) == .creditBreak)
    }

    @Test func endWithoutBeginIsNone() {
        var tracker = AwayTracker()
        #expect(tracker.ended(.systemSleep, at: t0, breakActive: false) == .none)
        #expect(!tracker.isAway)
    }

    @Test func wallClockGapDoesNotNeedTimerTicks() {
        var tracker = AwayTracker()
        _ = tracker.began(.systemSleep, at: t0)
        let back = t0.addingTimeInterval(40 * 60)
        #expect(tracker.ended(.systemSleep, at: back, breakActive: false) == .resetSitTimer)
    }

    @Test func resetThresholdIsTenMinutes() {
        #expect(AwayTracker.resetThreshold == 10 * 60)
    }

    @Test func secondSitAfterReturnTracksIndependently() {
        var tracker = AwayTracker()
        _ = tracker.began(.displaySleep, at: t0)
        _ = tracker.ended(.displaySleep, at: t0.addingTimeInterval(60), breakActive: false)
        let later = t0.addingTimeInterval(120)
        #expect(tracker.began(.screenLock, at: later) == .stopAccruing)
        #expect(
            tracker.ended(.screenLock, at: later.addingTimeInterval(11 * 60), breakActive: false)
                == .resetSitTimer
        )
    }

    @Test func duplicateBeginKeepsEarliestTimestamp() {
        var tracker = AwayTracker()
        #expect(tracker.began(.screenLock, at: t0) == .stopAccruing)
        #expect(tracker.began(.screenLock, at: t0.addingTimeInterval(30)) == .none)
        #expect(tracker.awaySince == t0)
        #expect(tracker.reasons == [.screenLock])
    }

    @Test func duplicateEndAfterClearIsNone() {
        var tracker = AwayTracker()
        _ = tracker.began(.systemSleep, at: t0)
        #expect(tracker.ended(.systemSleep, at: t0.addingTimeInterval(5), breakActive: false) == .resumeSit)
        #expect(tracker.ended(.systemSleep, at: t0.addingTimeInterval(10), breakActive: false) == .none)
        #expect(!tracker.isAway)
    }

    @Test func wakeWithoutUnlockStaysAwayUntilUnlock() {
        var tracker = AwayTracker()
        _ = tracker.began(.screenLock, at: t0)
        _ = tracker.began(.systemSleep, at: t0.addingTimeInterval(1))
        #expect(
            tracker.ended(.systemSleep, at: t0.addingTimeInterval(2 * 60), breakActive: false) == .none
        )
        #expect(tracker.isAway)
        #expect(tracker.awaySince == t0)
        #expect(
            tracker.ended(.screenLock, at: t0.addingTimeInterval(3 * 60), breakActive: false)
                == .resumeSit
        )
        #expect(!tracker.isAway)
    }

    @Test func longNestedAwayCreditsBreakOnlyWhenLastReasonClears() {
        var tracker = AwayTracker()
        _ = tracker.began(.screenLock, at: t0)
        _ = tracker.began(.systemSleep, at: t0)
        #expect(
            tracker.ended(.systemSleep, at: t0.addingTimeInterval(15 * 60), breakActive: true) == .none
        )
        #expect(
            tracker.ended(.screenLock, at: t0.addingTimeInterval(15 * 60), breakActive: true)
                == .creditBreak
        )
    }
}
