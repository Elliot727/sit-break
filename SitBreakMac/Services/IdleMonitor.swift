import CoreGraphics
import Foundation
import SitBreakCore

/// Session idle time from HID events. Does not require Accessibility permission.
@MainActor
final class IdleMonitor: IdleMeasuring {
    private let eventTypes: [CGEventType] = [
        .mouseMoved,
        .leftMouseDown,
        .rightMouseDown,
        .otherMouseDown,
        .scrollWheel,
        .keyDown,
        .flagsChanged,
        .tabletPointer,
    ]

    func idleSeconds(now: Date = Date()) -> TimeInterval {
        _ = now
        var shortest = TimeInterval.greatestFiniteMagnitude
        for type in eventTypes {
            let seconds = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: type)
            if seconds.isFinite {
                shortest = min(shortest, TimeInterval(seconds))
            }
        }
        if !shortest.isFinite || shortest == .greatestFiniteMagnitude {
            return 0
        }
        return max(0, shortest)
    }
}
