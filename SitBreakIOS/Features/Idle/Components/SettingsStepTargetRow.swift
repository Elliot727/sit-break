import SitBreakCore
import SwiftUI

struct SettingsStepTargetRow: View {
    var value: Int
    var onDecrease: () -> Void
    var onIncrease: () -> Void

    var body: some View {
        HStack {
            Text("Step Target")
            Spacer(minLength: SitBreakSpace.md)
            StepTargetControl(value: value, onDecrease: onDecrease, onIncrease: onIncrease)
        }
        .padding(.horizontal, SitBreakSpace.lg)
        .frame(minHeight: 52)
    }
}
