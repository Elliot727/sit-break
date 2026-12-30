import SwiftUI

struct TickerText: View {
    var text: String
    var value: Double

    var body: some View {
        Text(text)
            .foregroundStyle(PhoneColor.ink)
            .lineLimit(1)
            .contentTransition(.numericText(value: value))
            .animation(.snappy, value: text)
    }
}
