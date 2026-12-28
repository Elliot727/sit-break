import SitBreakCore
import SwiftUI

struct StepRing: View {
    var progress: Double
    var steps: Int
    var target: Int

    var body: some View {
        ZStack {
            Circle()
                .stroke(SitBreakStyle.track, lineWidth: SitBreakSpace.sm)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(SitBreakStyle.cobalt, style: StrokeStyle(lineWidth: SitBreakSpace.sm, lineCap: .round))
                .rotationEffect(.degrees(SitBreakLayout.ringStart))
                .animation(.easeOut(duration: SitBreakLayout.ringMotion), value: progress)
            VStack(spacing: 0) {
                Text("\(steps)")
                    .font(SitBreakFont.ringSteps)
                    .foregroundStyle(SitBreakStyle.ink)
                    .minimumScaleFactor(SitBreakLayout.minScale)
                    .lineLimit(1)
                Text("/ \(target)")
                    .font(SitBreakFont.ringTarget)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
            }
            .padding(.horizontal, SitBreakSpace.lg)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
