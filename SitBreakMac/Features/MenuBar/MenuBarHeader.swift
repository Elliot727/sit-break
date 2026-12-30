import SitBreakCore
import SwiftUI

struct MenuBarHeader: View {
    var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.xs) {
            Text(model.radioNote ?? model.statusText)
                .font(.subheadline)
                .foregroundStyle(SitBreakStyle.secondaryInk)
            Text(hero)
                .font(SitBreakFont.menuHero)
                .foregroundStyle(SitBreakStyle.ink)
                .lineLimit(1)
                .minimumScaleFactor(SitBreakLayout.minScale)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(SitBreakStyle.secondaryInk)
            Capsule()
                .fill(SitBreakStyle.hairline)
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Capsule()
                            .fill(SitBreakStyle.cobalt)
                            .frame(width: max(0, geo.size.width * progress))
                    }
                }
                .frame(height: SitBreakSpace.xs)
                .padding(.top, SitBreakSpace.md)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hero: String {
        if model.isBreakActive {
            return "\(model.reportedSteps) / \(model.settings.stepTarget)"
        }
        return model.formattedCountdown
    }

    private var subtitle: String {
        if model.isMicrophonePaused { return "Microphone in use" }
        if model.isPaused { return "Paused" }
        switch model.phase {
        case .idle:
            return "Starts when you sit"
        case .approachingLock:
            return "Pause to start"
        case .skipped:
            return "Skipped"
        case .dimRamp, .activeBreak:
            if model.settings.aptResetEnabled {
                let seconds = Int(model.settings.aptResetDuration.rounded())
                return "Then \(seconds)s posture"
            }
            return "\(model.settings.stepTarget) steps to unlock"
        case .sitting:
            return "\(model.settings.stepTarget) steps to unlock"
        }
    }

    private var progress: Double {
        if model.isBreakActive {
            guard model.settings.stepTarget > 0 else { return 0 }
            return min(1, Double(model.reportedSteps) / Double(model.settings.stepTarget))
        }
        return model.sitProgress
    }
}
