import Foundation
import SitBreakCore

/// Menu-bar countdown, title, and symbol. The engine clock itself is not observable.
struct MenuBarPresentation {
    var countdownText: String
    var title: String
    var symbol: String

    init(sitDuration: TimeInterval) {
        let text = SitBreakMenuCopy.format(sitDuration)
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
        countdownText = isBreakActive ? SitBreakMenuCopy.format(0) : SitBreakMenuCopy.format(remaining)
        title = SitBreakMenuCopy.title(
            countdown: countdownText,
            phase: phase,
            manualPaused: manualPaused,
            microphoneHold: microphoneHold
        )
        symbol = SitBreakMenuCopy.symbol(
            phase: phase,
            manualPaused: manualPaused,
            microphoneHold: microphoneHold
        )
    }

    static func statusText(phase: SitBreakPhase, manualPaused: Bool, microphoneHold: Bool) -> String {
        SitBreakMenuCopy.statusText(phase: phase, manualPaused: manualPaused, microphoneHold: microphoneHold)
    }

    static func format(_ interval: TimeInterval) -> String {
        SitBreakMenuCopy.format(interval)
    }
}
