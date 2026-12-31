import Foundation

/// Delay until the next whole second for the sit countdown label.
enum MacUnlockLabelTick {
    static func delay(untilNextSecond now: Date = Date()) -> TimeInterval {
        let fraction = now.timeIntervalSince1970.truncatingRemainder(dividingBy: 1)
        return fraction == 0 ? 1 : (1 - fraction)
    }
}
