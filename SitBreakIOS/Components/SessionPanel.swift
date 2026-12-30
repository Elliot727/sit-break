import SitBreakCore
import SwiftUI

struct SessionPanel<Extra: View>: View {
    var title: String
    var subtitle: String
    var warning: String? = nil
    var buttonTitle: String? = nil
    var buttonFilled = true
    var buttonEnabled = true
    var buttonAction: () -> Void = {}
    var footer: String? = nil
    var footerAction: () -> Void = {}
    @ViewBuilder var extra: () -> Extra

    var body: some View {
        VStack(spacing: SitBreakSpace.sm) {
            Text(title)
                .font(.system(size: 22, weight: .bold))
                .foregroundStyle(PhoneColor.ink)
                .multilineTextAlignment(.center)
            Text(subtitle)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(PhoneColor.secondary)
                .multilineTextAlignment(.center)
            if let warning {
                Text(warning)
                    .font(.system(size: 14))
                    .foregroundStyle(PhoneColor.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.top, SitBreakSpace.xs)
            }
            extra()
            Spacer(minLength: SitBreakSpace.lg)
            if let buttonTitle {
                InkButton(title: buttonTitle, filled: buttonFilled, enabled: buttonEnabled, action: buttonAction)
            }
            if let footer {
                SessionFooterLink(title: footer, action: footerAction)
            }
        }
        .padding(.horizontal, SitBreakSpace.xl)
        .padding(.top, SitBreakSpace.xxl)
        .padding(.bottom, SitBreakSpace.sm)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background {
            UnevenRoundedRectangle(
                cornerRadii: RectangleCornerRadii(
                    topLeading: PhoneMetrics.panelRadius,
                    bottomLeading: 0,
                    bottomTrailing: 0,
                    topTrailing: PhoneMetrics.panelRadius
                ),
                style: .continuous
            )
            .fill(PhoneColor.surface)
            .ignoresSafeArea(edges: .bottom)
        }
    }
}
