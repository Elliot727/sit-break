import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct StepPingCoalescerTests {
    @Test func sendsChangedCountsAtMostOncePerSecond() {
        var coalescer = StepPingCoalescer()
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(coalescer.note(10, now: t0) == 10)
        #expect(coalescer.note(10, now: t0.addingTimeInterval(0.2)) == nil)
        #expect(coalescer.note(11, now: t0.addingTimeInterval(0.2)) == nil)
        #expect(coalescer.flush(now: t0.addingTimeInterval(0.2)) == nil)
        #expect(coalescer.flush(now: t0.addingTimeInterval(1)) == 11)
        #expect(coalescer.note(12, now: t0.addingTimeInterval(2.5)) == 12)
    }

    @Test func resetAllowsTheSameCountAgain() {
        var coalescer = StepPingCoalescer()
        let t0 = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(coalescer.note(4, now: t0) == 4)
        coalescer.reset()
        #expect(coalescer.note(4, now: t0) == 4)
    }
}
