import SwiftUI

struct HeroNumber: View {
    var text: String
    var value: Double? = nil

    var body: some View {
        Text(text)
            .foregroundStyle(PhoneColor.ink)
            .lineLimit(1)
            .contentTransition(.numericText(value: value ?? 0))
    }
}
