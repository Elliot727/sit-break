import SitBreakCore
import SwiftUI

extension Color {
    init(_ rgba: SitBreakRGBA) {
        self.init(red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
    }
}

/// iPhone colors follow the grayscale mock. Mac and Watch map `SitBreakColor` themselves.
enum SitBreakStyle {
    static let canvas = PhoneColor.canvas
    static let ink = PhoneColor.ink
    static let secondaryInk = PhoneColor.secondary
    static let cobalt = Color(SitBreakColor.cobalt)
    static let unlocked = Color(SitBreakColor.unlocked)
    static let surface = PhoneColor.surface
    static let hairline = PhoneColor.hairline
    static let track = PhoneColor.track
}
