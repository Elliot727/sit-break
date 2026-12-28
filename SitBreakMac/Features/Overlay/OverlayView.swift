import SitBreakCore
import SwiftUI

struct OverlayView: View {
    var model: OverlayModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            stepRing
                .frame(width: SitBreakLayout.lockRing, height: SitBreakLayout.lockRing)
            if model.settings.aptResetEnabled {
                let seconds = Int(model.settings.aptResetDuration.rounded())
                Text("Then \(seconds)s posture")
                    .font(.title3)
                    .foregroundStyle(SitBreakStyle.caption)
                    .padding(.top, SitBreakSpace.lg)
            }
            Spacer(minLength: 0)
            SkipHoldControl(
                progress: model.skipHoldProgress,
                holdSeconds: model.skipHoldDuration,
                onHoldChanged: { model.onSkipHoldChanged?($0) },
                onHoldCompleted: { model.onSkipHoldCompleted?() }
            )
            .frame(maxWidth: SitBreakLayout.skipWidth)
            .padding(.bottom, SitBreakSpace.xxl)
        }
        .padding(.horizontal, SitBreakSpace.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SitBreakStyle.canvas.ignoresSafeArea())
        .contentShape(Rectangle())
        .preferredColorScheme(.light)
    }

    private var stepProgress: Double {
        guard model.settings.stepTarget > 0 else { return 0 }
        return min(1, Double(model.liveSteps) / Double(model.settings.stepTarget))
    }

    private var stepRing: some View {
        ZStack {
            Circle()
                .stroke(SitBreakStyle.lockTrack, lineWidth: SitBreakSpace.md)
            Circle()
                .trim(from: 0, to: stepProgress)
                .stroke(SitBreakStyle.ink, style: StrokeStyle(lineWidth: SitBreakSpace.md, lineCap: .round))
                .rotationEffect(.degrees(SitBreakLayout.ringStart))
                .animation(.easeOut(duration: SitBreakLayout.ringMotion), value: stepProgress)
            HStack(alignment: .firstTextBaseline, spacing: SitBreakSpace.sm) {
                Text("\(model.liveSteps)")
                    .font(SitBreakFont.lockSteps)
                    .foregroundStyle(SitBreakStyle.ink)
                Text("/ \(model.settings.stepTarget)")
                    .font(SitBreakFont.lockTarget)
                    .foregroundStyle(SitBreakStyle.caption)
            }
            .minimumScaleFactor(SitBreakLayout.minScale)
            .lineLimit(1)
            .padding(.horizontal, SitBreakSpace.xxl)
        }
    }
}
