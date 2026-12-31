/// Merges phone, Mac, and pedometer step totals for one Watch walk.
enum BreakWalkMerge {
    static func baseline(carried: Int, remoteLiveSteps: Int, stepTarget: Int) -> (carried: Int, baseline: Int) {
        let taken = max(carried, remoteLiveSteps)
        return (0, min(stepTarget, max(0, taken)))
    }

    static func adopt(carried: Int, liveSteps: Int) -> (carried: Int, remote: Int) {
        let remote = max(0, liveSteps)
        return (max(carried, remote), remote)
    }

    static func localTotal(baseline: Int, localSinceJoin: Int) -> Int {
        baseline + max(0, localSinceJoin)
    }

    static func applied(
        current: Int,
        incoming: Int,
        stepTarget: Int,
        carried: Int
    ) -> (steps: Int, carried: Int)? {
        let merged = min(stepTarget, max(current, max(0, incoming)))
        guard merged > current else { return nil }
        return (merged, max(carried, merged))
    }
}
