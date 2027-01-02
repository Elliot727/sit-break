import CoreGraphics
import Foundation
import SitBreakCore

/// Session idle time from HID events. Does not require Accessibility permission.
/// SitClock samples this on the existing tick; IdleCreditPolicy decides pause vs reset.
@MainActor
final class IdleMonitor: IdleMeasuring {
    /// `kCGAnyInputEventType` (`~0`). Per-type queries return 0 when that type has
    /// never happened, and the shortest of those zeros hides a real pause.
    private let anyInput = CGEventType(rawValue: UInt32.max)!

    func idleSeconds(now: Date = Date()) -> TimeInterval {
        _ = now
        let seconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: anyInput)
        guard seconds.isFinite else { return 0 }
        return max(0, seconds)
    }
}
