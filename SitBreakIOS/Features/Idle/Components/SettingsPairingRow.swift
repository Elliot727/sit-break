import SitBreakCore
import SwiftUI

struct SettingsPairingRow: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.sm) {
            Text("Mac")
            Text(session.pairingMessage)
                .foregroundStyle(PhoneColor.secondary)
            Button("Forget Mac") {
                session.forgetMac()
            }
        }
        .padding(.horizontal, SitBreakSpace.lg)
        .padding(.vertical, SitBreakSpace.md)
    }
}
