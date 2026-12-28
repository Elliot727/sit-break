import SitBreakCore
import SwiftUI

struct StepRing: View {
    var progress: Double
    var steps: Int
    var target: Int

    var body: some View {
        ZStack {
            Circle()
                .stroke(SitBreakStyle.track, lineWidth: SitBreakLayout.watchRingStroke)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(SitBreakStyle.cobalt, style: StrokeStyle(lineWidth: SitBreakLayout.watchRingStroke, lineCap: .round))
                .rotationEffect(.degrees(SitBreakLayout.ringStart))
                .animation(.easeOut(duration: SitBreakLayout.ringMotion), value: progress)
            VStack(spacing: SitBreakSpace.none) {
                Text("\(steps)")
                    .font(SitBreakFont.ringSteps)
                    .foregroundStyle(SitBreakStyle.ink)
                    .minimumScaleFactor(SitBreakLayout.minScaleHero)
                    .lineLimit(1)
                Text("/ \(target)")
                    .font(SitBreakFont.ringTarget)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
            }
            .padding(.horizontal, SitBreakSpace.xl)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
