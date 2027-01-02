import SwiftUI

struct MenuBarPairing: View {
    var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.sm) {
            if let pairingCode = model.pairingCode {
                Text(pairingCode)
                    .font(.title2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(SitBreakStyle.ink)
                Text("Enter this on iPhone. \(model.pairingSecondsRemaining)s left.")
                    .font(.caption)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
            }
            Button("Pair a device") {
                model.pairADevice()
            }
            .buttonStyle(.borderless)
            Button("Forget paired devices") {
                model.forgetPairedDevices()
            }
            .buttonStyle(.borderless)
        }
        .font(.subheadline)
        .foregroundStyle(SitBreakStyle.ink)
        .controlSize(.small)
    }
}
