import SitBreakCore
import SwiftUI

/// iPhone mock palette. SF via `Font.system`. The Watch uses the same grays. Mac keeps `SitBreakColor`.
enum PhoneColor {
    /// #F5F5F5
    static let canvas = Color(red: 245 / 255, green: 245 / 255, blue: 245 / 255)
    /// #111114
    static let ink = Color(red: 17 / 255, green: 17 / 255, blue: 20 / 255)
    /// #6B6B70
    static let secondary = Color(red: 107 / 255, green: 107 / 255, blue: 112 / 255)
    /// #E4E4E6
    static let track = Color(red: 228 / 255, green: 228 / 255, blue: 230 / 255)
    /// #E8E8EA
    static let hairline = Color(red: 232 / 255, green: 232 / 255, blue: 234 / 255)
    /// #B8B8BD
    static let offline = Color(red: 184 / 255, green: 184 / 255, blue: 189 / 255)
    /// #F2F2F7
    static let sheet = Color(red: 242 / 255, green: 242 / 255, blue: 247 / 255)
    /// #C4C4C9
    static let grabber = Color(red: 196 / 255, green: 196 / 255, blue: 201 / 255)
    static let surface = Color.white
}

/// Sizes from the iPhone mock that are not on the shared 4pt scale.
enum PhoneMetrics {
    static let buttonHeight: CGFloat = 56
    static let ring: CGFloat = 300
    /// 300pt ring with inner radius 0.86.
    static let ringStrokeRatio: CGFloat = 0.07
    static let panelRadius: CGFloat = 32
    static let pillHeight: CGFloat = 60
    static let sheetRadius: CGFloat = 38
    static let cardRadius: CGFloat = 14
    static let chipWidth: CGFloat = 104
    static let chipHeight: CGFloat = 30
    static let outlineWidth: CGFloat = 1.5
    /// Hit target plus the small gap under the status row.
    static let sessionHeaderHeight = SitBreakLayout.hit + SitBreakSpace.sm
    /// iPhone session card. These are not the Mac menu or lock sizes.
    static let panelMin: CGFloat = 280
    static let panelMax: CGFloat = 340
    static let panelShare: CGFloat = 0.4
    static let titleScale: CGFloat = 0.7
    static let captionScale: CGFloat = 0.8

    /// A frame side SwiftUI will accept. Zero is valid. Negative and non-finite are not.
    static func length(_ value: CGFloat) -> CGFloat {
        guard value.isFinite else { return 0 }
        return max(0, value)
    }
}
