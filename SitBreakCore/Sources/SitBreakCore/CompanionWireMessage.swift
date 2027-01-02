import Foundation

/// Typed WatchConnectivity payload. Convert to `[String: Any]` only inside a
/// WatchConnectivity adapter so the rest of the app never sends untyped dictionaries.
public struct CompanionWireMessage: Equatable, Sendable {
    public var event: String
    public var breakID: Int
    public var sentAt: Double
    public var count: Int?
    public var dueAt: Double?
    public var stepTarget: Int?
    public var walkOwner: WalkOwner?

    public init(
        event: String,
        breakID: Int,
        sentAt: Double = Date().timeIntervalSince1970,
        count: Int? = nil,
        dueAt: Double? = nil,
        stepTarget: Int? = nil,
        walkOwner: WalkOwner? = nil
    ) {
        self.event = event
        self.breakID = breakID
        self.sentAt = sentAt
        self.count = count
        self.dueAt = dueAt
        self.stepTarget = stepTarget
        self.walkOwner = walkOwner
    }
}
