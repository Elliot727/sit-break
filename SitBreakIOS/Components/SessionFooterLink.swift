import SitBreakCore
import SwiftUI

struct SessionFooterLink: View {
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(PhoneColor.secondary)
                .frame(maxWidth: .infinity)
                .frame(height: SitBreakLayout.hit)
        }
        .buttonStyle(.plain)
    }
}
