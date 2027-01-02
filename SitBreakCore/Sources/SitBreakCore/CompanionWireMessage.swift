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
    /// UUID string when paired. Empty string clears the Watch Keychain.
    public var pairedMacID: String?
    public var pairedSecret: String?
    public var pairedEpoch: Int?

    public init(
        event: String,
        breakID: Int,
        sentAt: Double = Date().timeIntervalSince1970,
        count: Int? = nil,
        dueAt: Double? = nil,
        stepTarget: Int? = nil,
        walkOwner: WalkOwner? = nil,
        pairedMacID: String? = nil,
        pairedSecret: String? = nil,
        pairedEpoch: Int? = nil
    ) {
        self.event = event
        self.breakID = breakID
        self.sentAt = sentAt
        self.count = count
        self.dueAt = dueAt
        self.stepTarget = stepTarget
        self.walkOwner = walkOwner
        self.pairedMacID = pairedMacID
        self.pairedSecret = pairedSecret
        self.pairedEpoch = pairedEpoch
    }

    public var pairedCredential: PairedMacCredential? {
        guard let pairedMacID, let uuid = UUID(uuidString: pairedMacID),
              let pairedSecret, let secret = Data(base64Encoded: pairedSecret),
              let pairedEpoch
        else { return nil }
        return PairedMacCredential(
            macID: uuid,
            secret: secret,
            secretEpoch: UInt16(clamping: pairedEpoch)
        )
    }

    public var clearsPairing: Bool {
        pairedMacID == ""
    }

    public static func pairing(_ credential: PairedMacCredential?) -> CompanionWireMessage {
        guard let credential else {
            return CompanionWireMessage(event: "unpair", breakID: 0, pairedMacID: "")
        }
        return CompanionWireMessage(
            event: "pair",
            breakID: 0,
            pairedMacID: credential.macID.uuidString,
            pairedSecret: credential.secret.base64EncodedString(),
            pairedEpoch: Int(credential.secretEpoch)
        )
    }
}
