import SwiftUI

struct StepRing: View {
    var progress: Double
    var steps: Int
    var target: Int

    var body: some View {
        ZStack {
            Circle()
                .stroke(SitBreakStyle.hairline, lineWidth: 12)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(SitBreakStyle.cobalt, style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.25), value: progress)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text("\(steps)")
                    .font(.system(size: 56, weight: .medium).monospacedDigit())
                    .foregroundStyle(SitBreakStyle.ink)
                Text("/ \(target)")
                    .font(.system(size: 22, weight: .regular).monospacedDigit())
                    .foregroundStyle(SitBreakStyle.secondaryInk)
            }
            .minimumScaleFactor(0.4)
            .lineLimit(1)
            .padding(.horizontal, 28)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
