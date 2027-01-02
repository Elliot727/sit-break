import Foundation

/// Six-digit code shown on the Mac and typed on the phone. Bootstrap only.
public struct PairingCode: Equatable, Hashable, Sendable {
    public let digits: String

    public init?(digits: String) {
        let trimmed = digits.filter(\.isNumber)
        guard trimmed.count == 6 else { return nil }
        self.digits = trimmed
    }

    public static func random<R: RandomNumberGenerator>(using generator: inout R) -> PairingCode {
        let value = Int.random(in: 0...999_999, using: &generator)
        return PairingCode(digits: String(format: "%06d", value))!
    }

    public static func random() -> PairingCode {
        var generator = SystemRandomNumberGenerator()
        return random(using: &generator)
    }

    /// `123 456` for the Mac menu.
    public var display: String {
        let chars = Array(digits)
        return "\(String(chars[0...2])) \(String(chars[3...5]))"
    }
}
