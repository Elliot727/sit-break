import SitBreakCore
import SwiftUI

struct HandshakeMark: View {
    var linked: Bool
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(PhoneColor.ink)
            .frame(width: 120, height: 120)
            .scaleEffect(linked ? 1 : (pulse ? 1 : 0.94))
            .onAppear { pulse = true }
            .animation(
                linked ? .default : .easeInOut(duration: SitBreakLayout.pulse).repeatForever(autoreverses: true),
                value: pulse
            )
    }
}
