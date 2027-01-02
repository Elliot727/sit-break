import SitBreakCore
import SwiftUI

struct SettingsPairingRow: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.sm) {
            Text(session.pairingMessage)
                .foregroundStyle(PhoneColor.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Forget Mac") {
                session.forgetMac()
            }
            .buttonStyle(.plain)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, SitBreakSpace.lg)
        .padding(.vertical, SitBreakSpace.md)
    }
}
