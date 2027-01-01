import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct SitBreakPhaseTests {
    @Test func rawValuesAreStable() throws {
        #expect(SitBreakPhase.idle.rawValue == "idle")
        #expect(SitBreakPhase.sitting.rawValue == "sitting")
        #expect(SitBreakPhase.approachingLock.rawValue == "approachingLock")
        #expect(SitBreakPhase.activeBreak.rawValue == "activeBreak")
        #expect(SitBreakPhase.skipped.rawValue == "skipped")
        let encoded = try JSONEncoder().encode(SitBreakPhase.activeBreak)
        #expect(try JSONDecoder().decode(SitBreakPhase.self, from: encoded) == .activeBreak)
        #expect(SitBreakOutcome.hit.rawValue == "hit")
        #expect(SitBreakOutcome.skip.rawValue == "skip")
    }
}
