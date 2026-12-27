import Foundation

/// Sit-break session phase. Mac overlay and Watch status map to these cases.
public enum SitBreakPhase: String, Codable, Equatable, Sendable {
    /// No sit session in progress (launch, after a completed break, or natural idle reset).
    case idle
    /// Accumulating active sitting time.
    case sitting
    /// Inside the pause-aware window: wait for 5–10s idle, or force at sitDuration + grace.
    case approachingLock
    /// 60-second dim/blur ramp before full lock.
    case dimRamp
    /// Full lock / active break until Watch unlock or skip.
    case activeBreak
    /// User completed the 5-second skip hatch for this session.
    case skipped
}

/// How the last session ended. Apps persist this via `DailyTallyStore`.
public enum SitBreakOutcome: String, Codable, Equatable, Sendable {
    case hit
    case skip
}
