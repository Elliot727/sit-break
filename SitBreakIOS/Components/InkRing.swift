import SwiftUI

struct InkRing<Label: View>: View {
    var progress: Double
    @ViewBuilder var label: () -> Label

    var body: some View {
        GeometryReader { geo in
            let side = PhoneMetrics.length(min(geo.size.width, geo.size.height))
            let stroke = side * PhoneMetrics.ringStrokeRatio
            let amount = min(1, max(0, progress))
            ZStack {
                Circle()
                    .stroke(PhoneColor.track, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                RingArc(amount: amount, stroke: stroke)
                label()
            }
            .frame(width: side, height: side)
            .position(
                x: PhoneMetrics.length(geo.size.width) / 2,
                y: PhoneMetrics.length(geo.size.height) / 2
            )
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
