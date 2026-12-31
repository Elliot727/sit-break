import Foundation
import SitBreakCore

enum PhoneClock {
    static func seconds(from clock: String) -> Int? {
        LiveActivityMapper.seconds(fromClock: clock)
    }

    static func breakAt(remaining seconds: Int) -> String {
        LiveActivityMapper.breakCaption(remaining: seconds, now: Date())
    }
}
