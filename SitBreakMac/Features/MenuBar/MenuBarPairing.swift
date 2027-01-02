import SitBreakCore
import SwiftUI

struct MenuBarPairing: View {
    var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.sm) {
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
