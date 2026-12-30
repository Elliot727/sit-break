import SwiftUI

struct OnboardingPill: View {
    var text: String

    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(PhoneColor.ink)
            .multilineTextAlignment(.center)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity)
            .frame(height: PhoneMetrics.pillHeight)
            .background(PhoneColor.surface, in: Capsule())
    }
}
