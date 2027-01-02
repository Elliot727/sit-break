import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct IdleCreditPolicyTests {
    @Test func zeroIdleIsNone() {
        let policy = IdleCreditPolicy(resetThreshold: 10 * 60)
        #expect(policy.decision(idleSeconds: 0) == .none)
        #expect(policy.decision(idleSeconds: -1) == .none)
    }

    @Test func idleBelowThresholdIsPause() {
        let policy = IdleCreditPolicy(resetThreshold: 10 * 60)
        #expect(policy.decision(idleSeconds: 1) == .pause)
        #expect(policy.decision(idleSeconds: 10 * 60 - 1) == .pause)
        #expect(policy.decision(idleSeconds: 5) == .pause)
    }

    @Test func idleAtOrAboveThresholdIsReset() {
        let policy = IdleCreditPolicy(resetThreshold: 10 * 60)
        #expect(policy.decision(idleSeconds: 10 * 60) == .reset)
        #expect(policy.decision(idleSeconds: 30 * 60) == .reset)
    }

    @Test func settingsInitUsesTheThreshold() {
        var settings = SitBreakSettings.default
        settings.idleCreditThreshold = 8 * 60
        let policy = IdleCreditPolicy(settings: settings)
        #expect(policy.decision(idleSeconds: 8 * 60 - 1) == .pause)
        #expect(policy.decision(idleSeconds: 8 * 60) == .reset)
    }

    @Test func zeroThresholdNeverResets() {
        let policy = IdleCreditPolicy(resetThreshold: 0)
        #expect(policy.decision(idleSeconds: 0) == .none)
        #expect(policy.decision(idleSeconds: 1) == .pause)
        #expect(policy.decision(idleSeconds: 10 * 60) == .pause)
    }
}
