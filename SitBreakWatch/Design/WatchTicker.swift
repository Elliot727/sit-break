import SitBreakCore
import SwiftUI

struct WatchTicker: View {
    var text: String
    var value: Double
    var foreground: Color = WatchColor.type

    var body: some View {
        Text(text)
            .foregroundStyle(foreground)
            .lineLimit(1)
            .minimumScaleFactor(SitBreakLayout.minScale)
            .contentTransition(.numericText(value: value))
            .animation(.snappy, value: text)
    }
}
