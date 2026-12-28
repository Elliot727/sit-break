import SitBreakCore
import SwiftUI

struct PostureSettingsSheet: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Settings")
                .font(.title3.weight(.semibold))
                .foregroundStyle(SitBreakStyle.ink)
                .padding(.horizontal, SitBreakSpace.xl)
                .padding(.top, SitBreakSpace.xxl)
            Toggle("Posture reset", isOn: posture)
                .tint(SitBreakStyle.cobalt)
                .padding(.horizontal, SitBreakSpace.xl)
                .padding(.top, SitBreakSpace.xl)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(SitBreakStyle.surface)
        .presentationDetents([.height(SitBreakLayout.sheet)])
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
