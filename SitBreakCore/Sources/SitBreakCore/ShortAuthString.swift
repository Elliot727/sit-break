import CryptoKit
import Foundation

/// Six-digit numeric comparison for match-and-approve pairing.
public struct ShortAuthString: Equatable, Hashable, Sendable {
    public let digits: String

    public init?(digits: String) {
        let trimmed = digits.filter(\.isNumber)
        guard trimmed.count == 6 else { return nil }
        self.digits = trimmed
    }

    /// `482 913`
    public var display: String {
        let chars = Array(digits)
        return "\(String(chars[0...2])) \(String(chars[3...5]))"
    }

    public static func make(
        macID: UUID,
        macPublic: Data,
        phonePublic: Data,
        macNonce: Data,
        phoneNonce: Data
    ) -> ShortAuthString {
        var message = macID.sitBreakBytes
        message.append(macPublic)
        message.append(phonePublic)
        message.append(macNonce)
        message.append(phoneNonce)
        let key = SymmetricKey(data: Data("sitbreak-sas-v1".utf8))
        let mac = HMAC<SHA256>.authenticationCode(for: message, using: key)
        let bytes = Array(mac.prefix(3))
        let twentyBits = (UInt32(bytes[0]) << 12) | (UInt32(bytes[1]) << 4) | (UInt32(bytes[2]) >> 4)
        let value = twentyBits % 1_000_000
        return ShortAuthString(digits: String(format: "%06d", value))!
    }
}
