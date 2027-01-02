import SitBreakCore
import SwiftUI

struct MenuBarView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: SitBreakSpace.lg) {
            MenuBarHeader(model: model)
            Text(model.phoneLinkLine)
                .font(.subheadline)
                .foregroundStyle(model.phoneLinked ? SitBreakStyle.unlocked : SitBreakStyle.secondaryInk)
            MenuBarActions(model: model)
            hairline
            MenuBarSettings(model: model)
            hairline
            MenuBarPairing(model: model)
            hairline
            Text("\(model.tally.hits) unlocked · \(model.tally.skipped) skipped")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(SitBreakStyle.secondaryInk)
            Button("Quit Take a Lap") {
                model.quit()
            }
            .buttonStyle(.borderless)
            .font(.subheadline)
            .foregroundStyle(SitBreakStyle.secondaryInk)
            .keyboardShortcut("q")
        }
        .padding(.horizontal, SitBreakSpace.lg)
        .padding(.vertical, SitBreakSpace.lg)
        .frame(width: SitBreakLayout.menuWidth)
        .tint(SitBreakStyle.ink)
        .preferredColorScheme(.light)
        .background(SitBreakStyle.canvas)
    }

    private var hairline: some View {
        Rectangle()
            .fill(SitBreakStyle.hairline)
            .frame(height: SitBreakSpace.hairline)
    }
}
