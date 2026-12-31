import Foundation

/// Posture-reset deadline. Remaining seconds stay on `BreakSessionModel` so views keep observing it.
enum APTResetClock {
    static func start(duration: TimeInterval, now: Date = Date()) -> (deadline: Date, remaining: Int) {
        (now.addingTimeInterval(duration), max(1, Int(duration.rounded())))
    }

    /// `nil` remaining means the window is over.
    static func remaining(deadline: Date, now: Date = Date()) -> Int? {
        let left = deadline.timeIntervalSince(now)
        if left <= 0 { return nil }
        return max(1, Int(left.rounded()))
    }
}
