import SitBreakCore
import SwiftUI

struct OverlayView: View {
    var model: OverlayModel

    /// #3A3C42 on #F7F6F2 is 10.2:1.
    private let caption = Color(red: 58 / 255, green: 60 / 255, blue: 66 / 255)
    /// #6E7076 on #F7F6F2 is 4.6:1. The ink arc on this track is 3.7:1.
    private let track = Color(red: 110 / 255, green: 112 / 255, blue: 118 / 255)

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            stepRing
                .frame(width: 280, height: 280)
            if model.settings.aptResetEnabled {
                let seconds = Int(model.settings.aptResetDuration.rounded())
                Text("Then \(seconds)s posture")
                    .font(.title3)
                    .foregroundStyle(caption)
                    .padding(.top, 18)
            }
            Spacer(minLength: 0)
            SkipHoldControl(
                progress: model.skipHoldProgress,
                holdSeconds: model.skipHoldDuration,
                onHoldChanged: { model.onSkipHoldChanged?($0) },
                onHoldCompleted: { model.onSkipHoldCompleted?() }
            )
            .frame(maxWidth: 320)
            .padding(.bottom, 28)
        }
        .padding(.horizontal, 32)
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
                .stroke(track, lineWidth: 12)
            Circle()
                .trim(from: 0, to: stepProgress)
                .stroke(SitBreakStyle.ink, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.25), value: stepProgress)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text("\(model.liveSteps)")
                    .font(.system(size: 64, weight: .medium).monospacedDigit())
                    .foregroundStyle(SitBreakStyle.ink)
                Text("/ \(model.settings.stepTarget)")
                    .font(.system(size: 24, weight: .regular).monospacedDigit())
                    .foregroundStyle(caption)
            }
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .padding(.horizontal, 28)
        }
    }
}
