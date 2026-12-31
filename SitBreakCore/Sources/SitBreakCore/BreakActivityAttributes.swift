#if os(iOS)
import ActivityKit
import Foundation

/// Lock Screen and Dynamic Island content for the iPhone app.
/// The Mac and the Watch do not start a Live Activity.
public struct BreakActivityAttributes: ActivityAttributes, Sendable {
    public typealias ContentState = LiveActivityContent

    public init() {}
}
#endif
