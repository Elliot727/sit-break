#if os(iOS)
import ActivityKit
import Foundation

/// Lock Screen and Dynamic Island content for the iPhone app.
/// The Mac and the Watch do not start a Live Activity.
public struct BreakActivityAttributes: ActivityAttributes, Sendable {
    public struct ContentState: Codable, Hashable, Sendable {
        public var title: String
        public var value: String
        public var caption: String
        /// Static fill, 0...1. The widget ignores this while `countsDown` has a range.
        public var progress: Double
        public var rangeStart: Date?
        public var rangeEnd: Date?
        /// The clock and the bar tick from `rangeStart` to `rangeEnd` without another update.
        public var countsDown: Bool
        public var symbol: String

        public init(
            title: String,
            value: String,
            caption: String,
            progress: Double,
            rangeStart: Date? = nil,
            rangeEnd: Date? = nil,
            countsDown: Bool = false,
            symbol: String
        ) {
            self.title = title
            self.value = value
            self.caption = caption
            self.progress = progress
            self.rangeStart = rangeStart
            self.rangeEnd = rangeEnd
            self.countsDown = countsDown
            self.symbol = symbol
        }
    }

    public init() {}
}
#endif
