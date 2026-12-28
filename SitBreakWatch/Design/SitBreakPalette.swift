import SitBreakCore
import SwiftUI

extension Color {
    init(_ rgba: SitBreakRGBA) {
        self.init(red: rgba.red, green: rgba.green, blue: rgba.blue, opacity: rgba.alpha)
    }
}

enum SitBreakStyle {
    static let canvas = Color.black
    static let ink = Color.white
    static let secondaryInk = Color.white.opacity(0.55)
    static let cobalt = Color(SitBreakColor.cobalt)
    static let unlocked = Color(SitBreakColor.watchUnlocked)
    static let track = Color.white.opacity(0.14)
}

enum SitBreakFont {
    static let tally = Font.system(size: SitBreakType.body, weight: .medium).monospacedDigit()
    static let countdown = Font.system(size: SitBreakType.display, weight: .medium).monospacedDigit()
    static let cue = Font.system(size: SitBreakType.caption)
    static let ringSteps = Font.system(size: SitBreakType.large, weight: .medium).monospacedDigit()
    static let ringTarget = Font.system(size: SitBreakType.caption, weight: .regular).monospacedDigit()
    static let status = Font.system(size: SitBreakType.caption, weight: .medium)
    static let unlock = Font.system(size: SitBreakType.caption, weight: .medium).monospacedDigit()
}
