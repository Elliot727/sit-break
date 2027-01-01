import Foundation

/// Menu-bar countdown, title, and symbol. The engine clock itself is not observable.
public enum SitBreakMenuCopy {
    public static func format(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    public static func statusText(phase: SitBreakPhase, manualPaused: Bool, microphoneHold: Bool) -> String {
        if manualPaused { return "Paused" }
        if microphoneHold { return "Microphone in use" }
        switch phase {
        case .idle: return "Idle"
        case .sitting: return "Sitting"
        case .approachingLock: return "Waiting for a pause"
        case .activeBreak: return "On a break"
        case .skipped: return "Skipped"
        }
    }

    public static func title(
        countdown: String,
        phase: SitBreakPhase,
        manualPaused: Bool,
        microphoneHold: Bool
    ) -> String {
        if manualPaused { return "Paused" }
        if microphoneHold { return countdown }
        switch phase {
        case .activeBreak: return "Break"
        case .approachingLock, .skipped, .idle, .sitting: return countdown
        }
    }

    public static func symbol(phase: SitBreakPhase, manualPaused: Bool, microphoneHold: Bool) -> String {
        if manualPaused { return "pause.fill" }
        if microphoneHold { return "mic.fill" }
        switch phase {
        case .activeBreak: return "figure.walk"
        case .approachingLock: return "clock"
        case .skipped: return "forward.fill"
        case .idle, .sitting: return "timer"
        }
    }
}
