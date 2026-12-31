import Foundation
import SitBreakCore

/// Menu-bar countdown, title, and symbol. The engine clock itself is not observable.
struct MenuBarPresentation {
    var countdownText: String
    var title: String
    var symbol: String

    init(sitDuration: TimeInterval) {
        let text = Self.format(sitDuration)
        countdownText = text
        title = text
        symbol = "timer"
    }

    mutating func refresh(
        phase: SitBreakPhase,
        remaining: TimeInterval,
        isBreakActive: Bool,
        manualPaused: Bool,
        microphoneHold: Bool
    ) {
        countdownText = isBreakActive ? Self.format(0) : Self.format(remaining)
        if manualPaused {
            title = "Paused"
            symbol = "pause.fill"
            return
        }
        if microphoneHold {
            title = countdownText
            symbol = "mic.fill"
            return
        }
        switch phase {
        case .activeBreak:
            title = "Break"
            symbol = "figure.walk"
        case .approachingLock:
            title = countdownText
            symbol = "clock"
        case .skipped:
            title = countdownText
            symbol = "forward.fill"
        case .idle, .sitting:
            title = countdownText
            symbol = "timer"
        }
    }

    static func statusText(phase: SitBreakPhase, manualPaused: Bool, microphoneHold: Bool) -> String {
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

    static func format(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
