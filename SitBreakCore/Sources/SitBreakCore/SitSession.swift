import Foundation

/// One stretch of active sitting on the Mac, closed at `end`.
public struct SitSession: Codable, Equatable, Sendable, Hashable {
    public var start: Date
    public var end: Date

    public init(start: Date, end: Date) {
        self.start = start
        self.end = end
    }

    public var duration: TimeInterval {
        max(0, end.timeIntervalSince(start))
    }
}
