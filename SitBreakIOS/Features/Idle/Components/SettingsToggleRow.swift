import SitBreakCore
import SwiftUI

struct SettingsToggleRow: View {
    var title: String
    @Binding var isOn: Bool

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: SitBreakSpace.md)
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .tint(PhoneColor.ink)
        }
        .padding(.horizontal, SitBreakSpace.lg)
        .frame(minHeight: 52)
    }
}
