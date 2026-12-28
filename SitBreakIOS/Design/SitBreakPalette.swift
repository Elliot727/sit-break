import SitBreakCore
import SwiftUI

extension Color {
    init(_ rgba: SitBreakRGBA) {
        self.init(red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
    }
}

enum SitBreakStyle {
    static let canvas = Color(SitBreakColor.canvas)
    static let ink = Color(SitBreakColor.ink)
    static let secondaryInk = Color(SitBreakColor.secondary)
    static let cobalt = Color(SitBreakColor.cobalt)
    static let unlocked = Color(SitBreakColor.unlocked)
    static let surface = Color.white
    static let hairline = Color(SitBreakColor.hairline)
    static let track = Color(SitBreakColor.track)
}

enum SitBreakFont {
    static let phoneHero = Font.system(size: SitBreakType.phoneHero, weight: .regular).monospacedDigit()
    static let ringSteps = Font.system(size: SitBreakType.phoneRing, weight: .medium).monospacedDigit()
    static let ringTarget = Font.system(size: SitBreakType.ringTarget, weight: .regular).monospacedDigit()
}
