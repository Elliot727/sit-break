import SitBreakCore
import SwiftUI

struct OnboardingPage<Hero: View, Middle: View>: View {
    var title: String
    var unit: String
    var hint: String
    var buttonTitle: String
    @ViewBuilder var hero: () -> Hero
    @ViewBuilder var middle: () -> Middle
    var action: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 28, weight: .bold))
                .foregroundStyle(PhoneColor.ink)
                .multilineTextAlignment(.center)
                .padding(.top, SitBreakSpace.lg)
            Spacer(minLength: SitBreakSpace.xl)
            hero()
            Text(unit)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(PhoneColor.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, SitBreakSpace.sm)
            Spacer(minLength: SitBreakSpace.xl)
            middle()
            Text(hint)
                .font(.system(size: 14))
                .foregroundStyle(PhoneColor.secondary)
                .multilineTextAlignment(.center)
                .padding(.top, SitBreakSpace.xl)
                .padding(.horizontal, SitBreakSpace.xl)
            Spacer(minLength: SitBreakSpace.lg)
        }
        .padding(.horizontal, SitBreakSpace.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PhoneColor.canvas.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            InkButton(title: buttonTitle, action: action)
                .padding(.horizontal, SitBreakSpace.xl)
                .padding(.bottom, SitBreakSpace.sm)
                .background(PhoneColor.canvas)
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}
