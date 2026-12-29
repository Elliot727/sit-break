import SitBreakCore
import SwiftUI

struct MenuBarView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: SitBreakSpace.lg) {
            MenuBarHeader(model: model)
            if model.showsCompanionIntro {
                companionIntro
            } else {
                Text(model.phoneLinkLine)
                    .font(.subheadline)
                    .foregroundStyle(model.phoneLinked ? SitBreakStyle.unlocked : SitBreakStyle.secondaryInk)
            }
            MenuBarActions(model: model)
            hairline
            MenuBarSettings(model: model)
            hairline
            Text("\(model.tally.hits) unlocked · \(model.tally.skipped) skipped")
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(SitBreakStyle.secondaryInk)
            Button("Quit Sit Break") {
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
        .tint(SitBreakStyle.cobalt)
        .preferredColorScheme(.light)
        .background(SitBreakStyle.canvas)
    }

    private var companionIntro: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.sm) {
            Text("Your Mac locks after you sit. Walk with your iPhone or Apple Watch to unlock.")
                .font(.subheadline)
                .foregroundStyle(SitBreakStyle.ink)
                .fixedSize(horizontal: false, vertical: true)
            Text("Open Sit Break on your iPhone.")
                .font(.subheadline)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            Text("The Watch app installs with the iPhone app.")
                .font(.subheadline)
                .foregroundStyle(SitBreakStyle.secondaryInk)
                .fixedSize(horizontal: false, vertical: true)
            Button("Got it") {
                model.dismissCompanionIntro()
            }
            .buttonStyle(.borderless)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(SitBreakStyle.cobalt)
        }
    }

    private var hairline: some View {
        Rectangle()
            .fill(SitBreakStyle.hairline)
            .frame(height: SitBreakSpace.hairline)
    }
}
