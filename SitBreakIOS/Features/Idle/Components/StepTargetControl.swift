import SitBreakCore
import SwiftUI

struct StepTargetControl: View {
    var value: Int
    var onDecrease: () -> Void
    var onIncrease: () -> Void

    var body: some View {
        HStack(spacing: SitBreakSpace.sm) {
            StepAdjustButton(title: "−", enabled: value > 50, action: onDecrease)
                .accessibilityLabel("Decrease step target")
            Text("\(value)")
                .font(.system(size: 16))
                .foregroundStyle(PhoneColor.secondary)
            StepAdjustButton(title: "+", enabled: value < 500, action: onIncrease)
                .accessibilityLabel("Increase step target")
        }
        .foregroundStyle(PhoneColor.secondary)
    }
}
