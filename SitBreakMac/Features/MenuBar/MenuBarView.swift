import SwiftUI

struct MenuBarView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 16) {
            MenuBarHeader(model: model)
            Text(model.phoneLinkLine)
                .font(.subheadline)
                .foregroundStyle(model.phoneLinked ? SitBreakStyle.unlocked : SitBreakStyle.secondaryInk)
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
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(width: 280)
        .tint(SitBreakStyle.cobalt)
        .preferredColorScheme(.light)
        .background(SitBreakStyle.canvas)
    }

    private var hairline: some View {
        Rectangle()
            .fill(SitBreakStyle.hairline)
            .frame(height: 1)
    }
}
