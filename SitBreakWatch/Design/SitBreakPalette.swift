import SitBreakCore
import SwiftUI

extension Color {
    init(_ rgba: SitBreakRGBA) {
        self.init(red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
    }
}

/// Black screens. Buttons and the link chip stay white with black text.
enum WatchColor {
    static let canvas = Color.black
    static let type = Color.white
    static let secondary = Color.white.opacity(0.55)
    /// #111114 text on the white button and chip.
    static let ink = Color(red: 17 / 255, green: 17 / 255, blue: 20 / 255)
    /// #B8B8BD
    static let offline = Color(red: 184 / 255, green: 184 / 255, blue: 189 / 255)
    static let surface = Color.white
}

enum SitBreakStyle {
    static let canvas = WatchColor.canvas
    static let ink = WatchColor.ink
    static let secondaryInk = WatchColor.secondary
    static let surface = WatchColor.surface
    static let offline = WatchColor.offline
}

enum WatchMetrics {
    static let disabledOpacity: Double = 0.3
}
