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
    static let caption = Color(SitBreakColor.caption)
    static let lockTrack = Color(SitBreakColor.lockTrack)
}

enum SitBreakFont {
    static let menuHero = Font.system(size: SitBreakType.menuHero, weight: .regular).monospacedDigit()
    static let lockSteps = Font.system(size: SitBreakType.lockSteps, weight: .medium).monospacedDigit()
    static let lockTarget = Font.system(size: SitBreakType.lockTarget, weight: .regular).monospacedDigit()
}
