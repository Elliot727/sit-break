import SitBreakCore
import SwiftUI

struct SettingsSitLengthRow: View {
    @Binding var minutes: Int
    var choices: [Int]

    var body: some View {
        HStack {
            Text("Sit Length")
            Spacer(minLength: SitBreakSpace.md)
            Picker("Sit Length", selection: $minutes) {
                ForEach(choices, id: \.self) { minutes in
                    Text("\(minutes) min").tag(minutes)
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .tint(PhoneColor.secondary)
        }
        .padding(.horizontal, SitBreakSpace.lg)
        .frame(minHeight: 52)
    }
}
