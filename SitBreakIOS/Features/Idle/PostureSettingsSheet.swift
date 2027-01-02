import SitBreakCore
import SwiftUI

struct PostureSettingsSheet: View {
    var session: BreakSessionModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            SettingsGrabber()
            SettingsTitleBar { dismiss() }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    SettingsSectionTitle(title: "Timer")
                    SettingsCard {
                        SettingsSitLengthRow(minutes: sitMinutes, choices: sitChoices)
                        SettingsDivider()
                        SettingsStepTargetRow(
                            value: session.settings.stepTarget,
                            onDecrease: { session.setStepTarget(session.settings.stepTarget - 10) },
                            onIncrease: { session.setStepTarget(session.settings.stepTarget + 10) }
                        )
                    }
                    SettingsSectionTitle(title: "Behavior")
                    SettingsCard {
                        SettingsToggleRow(title: "Posture Reset", isOn: posture)
                        SettingsDivider()
                        SettingsToggleRow(title: "Hold if mic in use", isOn: microphoneHold)
                        SettingsDivider()
                        SettingsToggleRow(title: "Show Live Activity", isOn: liveActivity)
                    }
                    SettingsSectionTitle(title: "Devices")
                    SettingsCard {
                        SettingsValueRow(title: "Mac", value: macValue, leadingDetail: true)
                        SettingsDivider()
                        SettingsPairingRow(session: session)
                        SettingsDivider()
                        SettingsValueRow(
                            title: "Apple Watch",
                            value: session.watchCompanionStatus.settingsLabel,
                            leadingDetail: true
                        )
                    }
                }
                .padding(.horizontal, SitBreakSpace.xl)
                .padding(.bottom, SitBreakSpace.xxl)
            }
        }
        .font(.system(size: 16))
        .foregroundStyle(PhoneColor.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(PhoneColor.sheet)
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .presentationCornerRadius(PhoneMetrics.sheetRadius)
        .presentationBackground(PhoneColor.sheet)
        .preferredColorScheme(.light)
    }

    private var sitMinutes: Binding<Int> {
        Binding(
            get: { session.settings.sitDurationMinutes },
            set: { session.setSitMinutes($0) }
        )
    }

    private var sitChoices: [Int] {
        var values = Array(stride(from: 15, through: 60, by: 5))
        let current = session.settings.sitDurationMinutes
        if !values.contains(current) {
            values.append(current)
            values.sort()
        }
        return values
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

    private var liveActivity: Binding<Bool> {
        Binding(
            get: { session.settings.showLiveActivity },
            set: { session.setShowLiveActivity($0) }
        )
    }

    private var macValue: String {
        switch MacPresence(isConnected: session.isConnected, connectionLabel: session.connectionLabel) {
        case .online: "Linked"
        case .searching: "Looking…"
        case .offline: "Offline"
        case .bluetoothOff: "Bluetooth off"
        case .bluetoothDenied: "Blocked"
        case .unpaired: CompanionPairingCopy.unpaired
        case .needsUpdate: CompanionPairingCopy.updateAll
        }
    }
}
