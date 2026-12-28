import SitBreakCore
import SwiftUI

struct StepRing: View {
    var progress: Double
    var steps: Int
    var target: Int

    var body: some View {
        ZStack {
            Circle()
                .stroke(SitBreakStyle.track, lineWidth: SitBreakLayout.phoneRingStroke)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(SitBreakStyle.cobalt, style: StrokeStyle(lineWidth: SitBreakLayout.phoneRingStroke, lineCap: .round))
                .rotationEffect(.degrees(SitBreakLayout.ringStart))
                .animation(.easeOut(duration: SitBreakLayout.ringMotion), value: progress)
            HStack(alignment: .firstTextBaseline, spacing: SitBreakSpace.s) {
                Text("\(steps)")
                    .font(SitBreakFont.ringSteps)
                    .foregroundStyle(SitBreakStyle.ink)
                Text("/ \(target)")
                    .font(SitBreakFont.ringTarget)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
            }
            .minimumScaleFactor(SitBreakLayout.minScaleTight)
            .lineLimit(1)
            .padding(.horizontal, SitBreakSpace.huge)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
