import SitBreakCore
import SwiftUI

struct SettingsSectionTitle: View {
    var title: String

    var body: some View {
        Text(title)
            .font(.system(size: 13))
            .foregroundStyle(PhoneColor.secondary)
            .padding(.leading, SitBreakSpace.lg)
            .padding(.top, SitBreakSpace.xl)
            .padding(.bottom, SitBreakSpace.sm)
    }
}
