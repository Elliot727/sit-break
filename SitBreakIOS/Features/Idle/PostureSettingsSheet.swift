import SitBreakCore
import SwiftUI

struct PostureSettingsSheet: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.none) {
            Text("Settings")
                .font(.title3.weight(.semibold))
                .foregroundStyle(SitBreakStyle.ink)
                .padding(.horizontal, SitBreakSpace.xxl)
                .padding(.top, SitBreakSpace.huge)
            Toggle("Posture reset", isOn: posture)
                .tint(SitBreakStyle.cobalt)
                .padding(.horizontal, SitBreakSpace.xxl)
                .padding(.top, SitBreakSpace.sheetGap)
            Spacer(minLength: SitBreakSpace.none)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(SitBreakStyle.surface)
        .presentationDetents([.height(SitBreakLayout.settingsSheet)])
        .presentationDragIndicator(.visible)
        .presentationBackground(SitBreakStyle.surface)
        .preferredColorScheme(.light)
    }

    private var posture: Binding<Bool> {
        Binding(
            get: { session.settings.aptResetEnabled },
            set: { session.setPostureResetEnabled($0) }
        )
    }
}
