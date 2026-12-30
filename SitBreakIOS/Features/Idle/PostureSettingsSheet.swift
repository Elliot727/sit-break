import SitBreakCore
import SwiftUI

struct PostureSettingsSheet: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.lg) {
            Text("Settings")
                .font(.title3.weight(.semibold))
                .foregroundStyle(SitBreakStyle.ink)
            Stepper(value: sitMinutes, in: 15...60, step: 5) {
                LabeledContent("Sit", value: "\(session.settings.sitDurationMinutes) min")
            }
            Stepper(value: stepTarget, in: 50...500, step: 10) {
                LabeledContent("Steps", value: "\(session.settings.stepTarget)")
            }
            Toggle("Posture reset", isOn: posture)
            Toggle("Hold if the mic is in use", isOn: microphoneHold)
            Spacer(minLength: 0)
        }
        .font(.body)
        .foregroundStyle(SitBreakStyle.ink)
        .tint(SitBreakStyle.cobalt)
        .padding(.horizontal, SitBreakSpace.xl)
        .padding(.top, SitBreakSpace.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(SitBreakStyle.surface)
        .presentationDetents([.height(Self.sheetHeight)])
        .presentationDragIndicator(.visible)
        .presentationBackground(SitBreakStyle.surface)
        .preferredColorScheme(.light)
    }

    private var sitMinutes: Binding<Int> {
        Binding(
            get: { session.settings.sitDurationMinutes },
            set: { session.setSitMinutes($0) }
        )
    }

    private var stepTarget: Binding<Int> {
        Binding(
            get: { session.settings.stepTarget },
            set: { session.setStepTarget($0) }
        )
    }

    private var posture: Binding<Bool> {
        Binding(
            get: { session.settings.aptResetEnabled },
            set: { session.setPostureResetEnabled($0) }
        )
    }

    private var microphoneHold: Binding<Bool> {
        Binding(
            get: { session.settings.holdForMicrophone },
            set: { session.setHoldForMicrophone($0) }
        )
    }

    /// Title plus the four controls from the Mac menu. Not a design token.
    private static let sheetHeight: CGFloat = 320
}
