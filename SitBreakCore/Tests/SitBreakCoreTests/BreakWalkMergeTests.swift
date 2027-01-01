import Testing
@testable import SitBreakCore

@Suite
struct BreakWalkMergeTests {
    @Test func baselineTakesTheHigherCarriedCountAndClearsCarry() {
        let seeded = BreakWalkMerge.baseline(carried: 40, remoteLiveSteps: 12, stepTarget: 150)
        #expect(seeded.carried == 0)
        #expect(seeded.baseline == 40)
        let capped = BreakWalkMerge.baseline(carried: 0, remoteLiveSteps: 400, stepTarget: 150)
        #expect(capped.baseline == 150)
    }

    @Test func adoptRaisesCarriedWithoutDropping() {
        let adopted = BreakWalkMerge.adopt(carried: 20, liveSteps: 35)
        #expect(adopted.carried == 35)
        #expect(adopted.remote == 35)
        let ignored = BreakWalkMerge.adopt(carried: 40, liveSteps: 10)
        #expect(ignored.carried == 40)
        #expect(ignored.remote == 10)
    }

    @Test func localTotalAddsPedometerDeltas() {
        #expect(BreakWalkMerge.localTotal(baseline: 40, localSinceJoin: 12) == 52)
        #expect(BreakWalkMerge.localTotal(baseline: 40, localSinceJoin: -3) == 40)
    }

    @Test func appliedIgnoresEqualOrLowerTotals() {
        #expect(
            BreakWalkMerge.applied(current: 50, incoming: 50, stepTarget: 150, carried: 50) == nil
        )
        let raised = BreakWalkMerge.applied(current: 50, incoming: 80, stepTarget: 150, carried: 40)
        #expect(raised?.steps == 80)
        #expect(raised?.carried == 80)
        let capped = BreakWalkMerge.applied(current: 140, incoming: 400, stepTarget: 150, carried: 140)
        #expect(capped?.steps == 150)
    }
}
