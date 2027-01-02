import SitBreakCore
import SwiftUI

struct SettingsPairingRow: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.sm) {
            Text("Mac pairing")
            TextField("6-digit code", text: pairingDigits)
                .keyboardType(.numberPad)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            Text(session.pairingMessage)
                .foregroundStyle(PhoneColor.secondary)
            Button("Pair") {
                session.pairWithMac()
            }
            Button("Forget Mac") {
                session.forgetMac()
            }
        }
        .padding(.horizontal, SitBreakSpace.lg)
        .padding(.vertical, SitBreakSpace.md)
    }

    private var pairingDigits: Binding<String> {
        Binding(
            get: { session.pairingDigits },
            set: { session.pairingDigits = String($0.filter(\.isNumber).prefix(6)) }
        )
    }
}
