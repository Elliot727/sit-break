import SitBreakCore
import SwiftUI

struct SettingsTitleBar: View {
    var onDone: () -> Void

    var body: some View {
        ZStack {
            Text("Settings")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(PhoneColor.ink)
            HStack {
                Spacer()
                Button("Done", action: onDone)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(PhoneColor.ink)
            }
        }
        .padding(.horizontal, SitBreakSpace.xl)
        .padding(.top, SitBreakSpace.md)
        .padding(.bottom, SitBreakSpace.sm)
    }
}
