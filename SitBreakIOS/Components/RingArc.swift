import SitBreakCore
import SwiftUI

struct RingArc: View {
    var amount: Double
    var stroke: CGFloat

    var body: some View {
        let style = StrokeStyle(lineWidth: stroke, lineCap: .round)
        Group {
            if amount >= 0.999 {
                Circle()
                    .stroke(PhoneColor.ink, style: style)
            } else if amount > 0.01 {
                Circle()
                    .trim(from: 0, to: amount)
                    .stroke(PhoneColor.ink, style: style)
                    .rotationEffect(.degrees(SitBreakLayout.ringStart))
                    .animation(.easeOut(duration: SitBreakLayout.ringMotion), value: amount)
            }
        }
    }
}
