import SitBreakCore
import SwiftUI

struct PhoneSessionScreen<Extra: View>: View {
    var title: String
    var presence: MacPresence
    var progress: Double
    var value: String
    /// Drives the direction of SwiftUI’s numeric text transition.
    var ticker: Double? = nil
    var caption: String
    var handoff: WalkHandoffIndicator? = nil
    var valueSize: CGFloat = 64,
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
            let width = PhoneMetrics.length(proxy.size.width)
            let height = PhoneMetrics.length(proxy.size.height)
            let belowHeader = PhoneMetrics.length(height - PhoneMetrics.sessionHeaderHeight)
            let preferredPanel = min(
                PhoneMetrics.panelMax,
                max(PhoneMetrics.panelMin, height * PhoneMetrics.panelShare)
            )
            let panelHeight = min(preferredPanel, belowHeader)
            let ring = min(
                PhoneMetrics.ring,
                PhoneMetrics.length(width - SitBreakSpace.xl * 2),
                PhoneMetrics.length(belowHeader - panelHeight)
            )
            VStack(spacing: 0) {
                SessionHeader(title: title, presence: presence)
                InkRing(progress: progress) {
                    VStack(spacing: SitBreakSpace.sm) {
                        TickerText(text: value, value: ticker ?? 0)
                            .font(.system(size: valueSize, weight: .bold))
                        Text(caption)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(PhoneColor.secondary)
                            .multilineTextAlignment(.center)
                            .lineLimit(2)
                            .minimumScaleFactor(PhoneMetrics.captionScale)
                        if let handoff {
                            Label(handoff.label, systemImage: handoff.symbol)
                                .font(.system(size: 13, weight: .medium))
                                .foregroundStyle(PhoneColor.secondary)
                                .labelStyle(.titleAndIcon)
                                .lineLimit(1)
                                .minimumScaleFactor(PhoneMetrics.captionScale)
                        }
                    }
                    .padding(.horizontal, SitBreakSpace.xl)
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
