import SwiftUI

struct SitLengthStepView: View {
    @Binding var minutes: Int
    var onSet: () -> Void

    var body: some View {
        OnboardingPage(
            title: "How long is\nyour focus block?",
            unit: "minutes",
            hint: "You can change this any time in Settings.",
            buttonTitle: "Set my block",
            hero: {
                HeroNumber(text: "\(minutes)", value: Double(minutes))
                    .font(.system(size: 176, weight: .bold))
            },
            middle: {
                BlockPicker(selection: minutes) { minutes = $0 }
            },
            action: onSet
        )
    }
}
