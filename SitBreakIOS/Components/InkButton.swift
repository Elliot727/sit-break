import SwiftUI

struct InkButton: View {
    var title: String
    var filled = true
    var enabled = true
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(filled ? Color.white : PhoneColor.ink)
                .frame(maxWidth: .infinity)
                .frame(height: PhoneMetrics.buttonHeight)
                .background {
                    if filled {
                        Capsule().fill(PhoneColor.ink)
                    } else {
                        Capsule().strokeBorder(PhoneColor.ink, lineWidth: PhoneMetrics.outlineWidth)
                    }
                }
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
        .opacity(enabled ? 1 : 0.3)
    }
}
