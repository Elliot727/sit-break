import CoreGraphics

/// Shared spacing scale. Views use these names instead of raw points.
public enum SitBreakSpace {
    public static let none: CGFloat = 0
    public static let hairline: CGFloat = 1
    public static let xxs: CGFloat = 2
    public static let xs: CGFloat = 4
    public static let tight: CGFloat = 5
    public static let s: CGFloat = 6
    public static let dotGap: CGFloat = 7
    public static let sm: CGFloat = 8
    public static let m: CGFloat = 10
    public static let l: CGFloat = 12
    public static let menuPad: CGFloat = 14
    public static let xl: CGFloat = 16
    public static let ringGap: CGFloat = 18
    public static let xxl: CGFloat = 20
    public static let sheetGap: CGFloat = 22
    public static let screen: CGFloat = 24
    public static let huge: CGFloat = 28
    public static let page: CGFloat = 32
    public static let setupTop: CGFloat = 36
}

public enum SitBreakRadius {
    public static let menu: CGFloat = 8
    public static let control: CGFloat = 12
}

/// Type sizes in points. Each app turns these into SwiftUI fonts.
public enum SitBreakType {
    public static let fine: CGFloat = 10
    public static let caption: CGFloat = 11
    public static let small: CGFloat = 12
    public static let footnote: CGFloat = 13
    public static let body: CGFloat = 17
    public static let ringTarget: CGFloat = 22
    public static let lockTarget: CGFloat = 24
    public static let watchSteps: CGFloat = 34
    public static let menuHero: CGFloat = 44
    public static let watchCountdown: CGFloat = 46
    public static let phoneRing: CGFloat = 56
    public static let lockSteps: CGFloat = 64
    public static let phoneHero: CGFloat = 76
}

/// Fixed layout sizes that are not part of the spacing scale.
public enum SitBreakLayout {
    public static let menuWidth: CGFloat = 280
    public static let lockRing: CGFloat = 280
    public static let skipMaxWidth: CGFloat = 320
    public static let phoneRingMax: CGFloat = 340
    public static let phoneDot: CGFloat = 6
    public static let watchDot: CGFloat = 5
    public static let gearHit: CGFloat = 44
    public static let phoneRingStroke: CGFloat = 10
    public static let lockRingStroke: CGFloat = 12
    public static let watchRingStroke: CGFloat = 8
    public static let menuProgress: CGFloat = 3
    public static let skipBar: CGFloat = 8
    public static let settingsSheet: CGFloat = 168
    public static let minScaleTight: CGFloat = 0.4
    public static let minScaleHero: CGFloat = 0.5
    public static let minScaleMenu: CGFloat = 0.6
    public static let minScaleWatch: CGFloat = 0.7
    public static let minScalePosture: CGFloat = 0.8
    public static let dimmed: Double = 0.2
    public static let watchSecondary: Double = 0.55
    public static let watchTrack: Double = 0.14
    public static let ringMotion: Double = 0.25
    public static let pulse: Double = 1.4
    /// Rings start at 12 o’clock.
    public static let ringStart: Double = -90
}

/// sRGB channels. `init` takes 0...255 so the hex values stay readable.
public struct SitBreakRGBA: Sendable, Equatable {
    public let red: Double
    public let green: Double
    public let blue: Double
    public let alpha: Double

    public init(_ red: Double, _ green: Double, _ blue: Double, alpha: Double = 1) {
        self.red = red / 255
        self.green = green / 255
        self.blue = blue / 255
        self.alpha = alpha
    }
}

public enum SitBreakColor {
    /// #F7F6F2
    public static let canvas = SitBreakRGBA(247, 246, 242)
    /// #141518
    public static let ink = SitBreakRGBA(20, 21, 24)
    /// #62656E
    public static let secondary = SitBreakRGBA(98, 101, 110)
    /// #1D5BFF
    public static let cobalt = SitBreakRGBA(29, 91, 255)
    /// #15803D
    public static let unlocked = SitBreakRGBA(21, 128, 61)
    /// #E8E6DF
    public static let hairline = SitBreakRGBA(232, 230, 223)
    /// #C4C1B8
    public static let track = SitBreakRGBA(196, 193, 184)
    /// #3A3C42 lock-screen caption
    public static let caption = SitBreakRGBA(58, 60, 66)
    /// #6E7076 lock-screen ring track
    public static let lockTrack = SitBreakRGBA(110, 112, 118)
    /// #22C55E watch unlocked
    public static let watchUnlocked = SitBreakRGBA(34, 197, 94)
}
