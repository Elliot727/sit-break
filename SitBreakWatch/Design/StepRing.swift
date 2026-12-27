import SwiftUI

struct StepRing: View {
    var progress: Double
    var steps: Int
    var target: Int

    var body: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: 8)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(SitBreakStyle.cobalt, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.25), value: progress)
            VStack(spacing: 0) {
                Text("\(steps)")
                    .font(.system(size: 34, weight: .medium).monospacedDigit())
                    .foregroundStyle(SitBreakStyle.ink)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("/ \(target)")
                    .font(.system(size: 13, weight: .regular).monospacedDigit())
                    .foregroundStyle(SitBreakStyle.secondaryInk)
            }
            .padding(.horizontal, 16)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
