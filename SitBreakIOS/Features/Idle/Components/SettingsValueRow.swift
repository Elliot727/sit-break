import SitBreakCore
import SwiftUI

struct SettingsValueRow: View {
    var title: String
    var value: String
    /// Title and value share the left edge. Devices uses this.
    var leadingDetail = false

    var body: some View {
        Group {
            if leadingDetail {
                VStack(alignment: .leading, spacing: SitBreakSpace.xs) {
                    Text(title)
                    Text(value)
                        .foregroundStyle(PhoneColor.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack {
                    Text(title)
                    Spacer(minLength: SitBreakSpace.md)
                    Text(value)
                        .foregroundStyle(PhoneColor.secondary)
                }
            }
        }
        .padding(.horizontal, SitBreakSpace.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(minHeight: 52)
    }
}
