import Foundation
import SitBreakCore

/// Overlay skip-hold progress. Completing this path is the only Mac skip.
@MainActor
struct SkipHold {
    var progress: Double = 0
    private var wallStart: Date?

    mutating func begin(engine: SitBreakEngine, at clockNow: Date) {
        wallStart = Date()
        engine.beginSkipHold(at: clockNow)
    }

    mutating func cancel(engine: SitBreakEngine) {
        engine.cancelSkipHold()
        wallStart = nil
        progress = 0
    }

    mutating func complete(engine: SitBreakEngine) {
        engine.skip()
        wallStart = nil
        progress = 0
    }

    /// Updates progress. Returns true when the hold has reached 1 and should complete.
    mutating func update(engine: SitBreakEngine) -> Bool {
        guard let start = wallStart else {
            progress = 0
            return false
        }
        let duration = max(0.1, engine.timing.skipHoldDuration)
        progress = min(1, Date().timeIntervalSince(start) / duration)
        return progress >= 1
    }
}
