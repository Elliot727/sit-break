import CoreGraphics

/// 4pt spacing. `hairline` is the 1pt stroke and divider.
public enum SitBreakSpace {
    public static let hairline: CGFloat = 1
    public static let xs: CGFloat = 4
    public static let sm: CGFloat = 8
    public static let md: CGFloat = 12
    public static let lg: CGFloat = 16
    public static let xl: CGFloat = 24
    public static let xxl: CGFloat = 32
}

public enum SitBreakRadius {
    public static let sm: CGFloat = 8
    public static let md: CGFloat = 12
}

/// 4pt type scale. Each app turns these into SwiftUI fonts.
public enum SitBreakType {
    public static let caption: CGFloat = 12
    public static let body: CGFloat = 16
    public static let title: CGFloat = 24
    public static let large: CGFloat = 32
    public static let display: CGFloat = 44
    public static let ring: CGFloat = 56
    public static let lock: CGFloat = 64
    public static let hero: CGFloat = 76
}

/// Frames and motion that are not the spacing scale.
/// Strokes and dots use `SitBreakSpace`.
public enum SitBreakLayout {
    public static let menuWidth: CGFloat = 280
    public static let lockRing: CGFloat = 280
    public static let skipWidth: CGFloat = 320
    public static let phoneRing: CGFloat = 340
    public static let sheet: CGFloat = 168
    public static let hit: CGFloat = 44
    public static let minScale: CGFloat = 0.5
    public static let dimmed: Double = 0.2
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
