import SwiftUI

struct SettingsCard<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(spacing: 0) {
            content()
        }
        .background(PhoneColor.surface, in: RoundedRectangle(cornerRadius: PhoneMetrics.cardRadius, style: .continuous))
    }
}
