import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct WatchConnectivityFreshnessTests {
    @Test func zeroTimestampIsStale() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(!WatchConnectivityFreshness.isFresh(sentAt: 0, now: now))
        #expect(!WatchConnectivityEnvelope(event: "startBreak", sentAt: 0, breakID: 1).isFresh(at: now))
    }

    @Test func twentyMinuteWindow() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let fresh = now.timeIntervalSince1970 - 19 * 60
        let stale = now.timeIntervalSince1970 - 21 * 60
        #expect(WatchConnectivityFreshness.isFresh(sentAt: fresh, now: now))
        #expect(!WatchConnectivityFreshness.isFresh(sentAt: stale, now: now))
        let envelope = WatchConnectivityEnvelope(
            event: "startBreak",
            sentAt: fresh,
            breakID: 9,
            count: 12,
            stepTarget: 150,
            dueAt: now.timeIntervalSince1970
        )
        #expect(envelope.isFresh(at: now))
        #expect(abs(envelope.age(at: now) - 19 * 60) < 0.001)
        #expect(envelope.breakID == 9)
        #expect(envelope.count == 12)
    }
}
