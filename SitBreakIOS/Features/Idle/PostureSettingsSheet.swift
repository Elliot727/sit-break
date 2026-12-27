import SwiftUI

struct PostureSettingsSheet: View {
    var session: BreakSessionModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Toggle("Posture reset", isOn: posture)
                    .tint(SitBreakStyle.cobalt)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 16)
                Rectangle()
                    .fill(SitBreakStyle.hairline)
                    .frame(height: 1)
                Spacer(minLength: 0)
            }
            .background(SitBreakStyle.surface)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.height(220)])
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
