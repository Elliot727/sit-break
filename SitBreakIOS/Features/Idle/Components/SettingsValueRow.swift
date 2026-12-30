import SitBreakCore
import SwiftUI

struct SettingsValueRow: View {
    var title: String
    var value: String

    var body: some View {
        HStack {
            Text(title)
            Spacer(minLength: SitBreakSpace.md)
            Text(value)
                .foregroundStyle(PhoneColor.secondary)
        }
        .padding(.horizontal, SitBreakSpace.lg)
        .frame(minHeight: 52)
    }
}
