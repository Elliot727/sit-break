import SitBreakCore
import SwiftUI

struct MenuBarLabel: View {
    let phase: SitBreakPhase
    let isPaused: Bool
    var isMicrophonePaused: Bool = false
    let countdown: String

    var body: some View {
        HStack(spacing: SitBreakSpace.xs) {
            Image(systemName: symbolName)
            Text(labelText)
                .monospacedDigit()
        }
    }

    private var labelText: String {
        if isMicrophonePaused { return "Microphone in use" }
        if isPaused { return "Paused" }
        switch phase {
        case .dimRamp, .activeBreak:
            return "Break"
        default:
            return countdown
        }
    }

    private var symbolName: String {
        if isMicrophonePaused { return "mic.fill" }
        if isPaused { return "pause.fill" }
        switch phase {
        case .approachingLock:
            return "clock"
        case .dimRamp, .activeBreak:
            return "figure.walk"
        case .skipped:
            return "forward.fill"
        case .idle, .sitting:
            return "timer"
        }
    }
}
