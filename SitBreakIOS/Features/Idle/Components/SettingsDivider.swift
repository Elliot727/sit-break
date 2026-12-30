import SitBreakCore
import SwiftUI

struct SettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(PhoneColor.hairline)
            .frame(height: SitBreakSpace.hairline)
            .padding(.leading, SitBreakSpace.lg)
    }
}
