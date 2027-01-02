import Foundation

/// Long-term Mac identity stored in the Keychain on each device.
public struct PairedMacCredential: Equatable, Sendable, Codable {
    public var macID: UUID
    public var secret: Data
    public var secretEpoch: UInt16

    public init(macID: UUID, secret: Data, secretEpoch: UInt16) {
        self.macID = macID
        self.secret = secret
        self.secretEpoch = secretEpoch
    }

    public static let secretLength = 16

    /// After #34, persist this Mac ID with the offline unlock queue and drop
    /// a snapshot that belongs to a different (or forgotten) Mac.
    public func ownsQueuedUnlock(macID: UUID?) -> Bool {
        guard let macID else { return false }
        return self.macID == macID
    }
}
