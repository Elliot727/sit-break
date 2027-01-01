import SitBreakCore
import SwiftUI

struct PrimaryBreakButton: View {
    var title: String
    var enabled = true
    var isPrimaryAction = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: SitBreakType.body, weight: .semibold))
                .foregroundStyle(WatchColor.ink)
                .frame(maxWidth: .infinity)
                .frame(height: SitBreakLayout.hit)
                .background(Capsule().fill(Color.white))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : WatchMetrics.disabledOpacity)
        .watchHandGesturePrimary(isPrimaryAction && enabled)
    }
}
