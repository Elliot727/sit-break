import SitBreakCore
import SwiftUI

struct WatchSessionScreen<Extra: View>: View {
    var presence: MacPresence
    var value: String
    var ticker: Double? = nil
    var caption: String
    var buttonTitle: String? = nil
    var buttonEnabled = true
    var isPrimaryAction = false
    var buttonAction: () -> Void = {}
    var skipTitle: String? = nil
    var skipAction: () -> Void = {}
    @ViewBuilder var extra: () -> Extra

    var body: some View {
        VStack(spacing: SitBreakSpace.xs) {
            ConnectionStatus(presence: presence)
            Spacer(minLength: 0)
            VStack(spacing: SitBreakSpace.xs) {
                WatchTicker(text: value, value: ticker ?? 0)
                    .font(.system(size: SitBreakType.large, weight: .bold))
                Text(caption)
                    .font(.system(size: SitBreakType.caption, weight: .medium))
                    .foregroundStyle(WatchColor.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(SitBreakLayout.minScale)
            }
            .padding(.horizontal, SitBreakSpace.sm)
            Spacer(minLength: 0)
            extra()
            if let buttonTitle {
                PrimaryBreakButton(
                    title: buttonTitle,
                    enabled: buttonEnabled,
                    isPrimaryAction: isPrimaryAction,
                    action: buttonAction
                )
            }
            if let skipTitle {
                PrimaryBreakButton(
                    title: skipTitle,
                    isPrimaryAction: false,
                    action: skipAction
                )
            }
        }
        .padding(.horizontal, SitBreakSpace.xs)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
