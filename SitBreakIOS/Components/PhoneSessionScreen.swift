import SwiftUI

struct PhoneSessionScreen<Extra: View>: View {
    var title: String
    var presence: MacPresence
    var progress: Double
    var value: String
    /// Drives the direction of SwiftUI’s numeric text transition.
    var ticker: Double? = nil
    var caption: String
    var valueSize: CGFloat = 64
    var panelTitle: String
    var panelSubtitle: String
    var warning: String? = nil
    var buttonTitle: String? = nil
    var buttonFilled = true
    var buttonEnabled = true
    var buttonAction: () -> Void = {}
    var footer: String? = nil
    var footerAction: () -> Void = {}
    @ViewBuilder var extra: () -> Extra

    var body: some View {
        GeometryReader { proxy in
            let headerHeight: CGFloat = 52
            let panelHeight = min(340, max(280, proxy.size.height * 0.4))
            let ring = min(
                PhoneMetrics.ring,
                proxy.size.width - 48,
                max(120, proxy.size.height - headerHeight - panelHeight)
            )
            VStack(spacing: 0) {
                SessionHeader(title: title, presence: presence)
                InkRing(progress: progress) {
                    VStack(spacing: 6) {
                        TickerText(text: value, value: ticker ?? 0)
                            .font(.system(size: valueSize, weight: .bold))
                        Text(caption)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(PhoneColor.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                    }
                    .padding(.horizontal, 24)
                    .accessibilityElement(children: .combine)
                }
                .frame(width: ring, height: ring)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                SessionPanel(
                    title: panelTitle,
                    subtitle: panelSubtitle,
                    warning: warning,
                    buttonTitle: buttonTitle,
                    buttonFilled: buttonFilled,
                    buttonEnabled: buttonEnabled,
                    buttonAction: buttonAction,
                    footer: footer,
                    footerAction: footerAction,
                    extra: extra
                )
                .frame(height: panelHeight)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(PhoneColor.canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden(true)
    }
}
