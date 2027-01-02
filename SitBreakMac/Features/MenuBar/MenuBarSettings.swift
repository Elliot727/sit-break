import SitBreakCore
import SwiftUI

struct MenuBarSettings: View {
    @Bindable var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.sm) {
            Stepper(value: sitMinutes, in: 15...60, step: 5) {
                LabeledContent("Sit", value: "\(model.settings.sitDurationMinutes) min")
            }
            Stepper(value: stepTarget, in: 50...500, step: 10) {
                LabeledContent("Steps", value: "\(model.settings.stepTarget)")
            }
            Stepper(value: idleCreditMinutes, in: 5...60, step: 5) {
                LabeledContent("Idle credit", value: "\(model.settings.idleCreditMinutes) min")
            }
            Toggle("Posture reset", isOn: aptReset)
            Toggle("Hold if the mic is in use", isOn: microphoneHold)
            Toggle("Show Live Activity", isOn: showLiveActivity)
        }
        .font(.subheadline)
        .foregroundStyle(SitBreakStyle.ink)
        .tint(SitBreakStyle.ink)
        .controlSize(.small)
    }

    private var sitMinutes: Binding<Int> {
        Binding(
            get: { model.settings.sitDurationMinutes },
            set: { minutes in
                var next = model.settings
                next.sitDurationMinutes = minutes
                model.settings = next
            }
        )
    }

    private var stepTarget: Binding<Int> {
        Binding(
            get: { model.settings.stepTarget },
            set: { steps in
                var next = model.settings
                next.stepTarget = steps
                model.settings = next
            }
        )
    }

    private var idleCreditMinutes: Binding<Int> {
        Binding(
            get: { model.settings.idleCreditMinutes },
            set: { minutes in
                var next = model.settings
                next.idleCreditMinutes = minutes
                model.settings = next
            }
        )
    }

    private var aptReset: Binding<Bool> {
        Binding(
            get: { model.settings.aptResetEnabled },
            set: { enabled in
                var next = model.settings
                next.aptResetEnabled = enabled
                next.aptResetDuration = 30
                model.settings = next
            }
        )
    }

    private var microphoneHold: Binding<Bool> {
        Binding(
            get: { model.settings.holdForMicrophone },
            set: { enabled in
                var next = model.settings
                next.holdForMicrophone = enabled
                model.settings = next
            }
        )
    }

    private var showLiveActivity: Binding<Bool> {
        Binding(
            get: { model.settings.showLiveActivity },
            set: { enabled in
                var next = model.settings
                next.showLiveActivity = enabled
                model.settings = next
            }
        )
    }
}
