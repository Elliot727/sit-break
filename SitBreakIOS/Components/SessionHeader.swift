import SitBreakCore
import SwiftUI

struct SessionHeader: View {
    var title: String
    var presence: MacPresence

    var body: some View {
        HStack(alignment: .center, spacing: SitBreakSpace.md) {
            Text(title)
                .font(.system(size: 26, weight: .bold))
                .foregroundStyle(PhoneColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(PhoneMetrics.titleScale)
                .frame(maxWidth: .infinity, alignment: .leading)
            LinkChip(presence: presence)
        }
        .padding(.horizontal, SitBreakSpace.xl)
        .frame(height: PhoneMetrics.sessionHeaderHeight)
    }
}
