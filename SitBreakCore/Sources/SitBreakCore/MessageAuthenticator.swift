import CryptoKit
import Foundation

/// HMAC-SHA256 tags over payload + connection nonce + write counter.
public struct MessageAuthenticator: Sendable {
    public static let tagLength = 8

    private let key: SymmetricKey

    public init(secret: Data) {
        self.key = SymmetricKey(data: secret)
    }

    public func tag(payload: Data, nonce: Data, counter: UInt32) -> Data {
        let mac = HMAC<SHA256>.authenticationCode(for: signedBytes(payload: payload, nonce: nonce, counter: counter), using: key)
        return Data(mac.prefix(Self.tagLength))
    }

    public func verify(payload: Data, nonce: Data, counter: UInt32, tag: Data) -> Bool {
        SecureCompare.equal(self.tag(payload: payload, nonce: nonce, counter: counter), tag)
    }

    private func signedBytes(payload: Data, nonce: Data, counter: UInt32) -> Data {
        var data = Data()
        data.append(nonce)
        var little = counter.littleEndian
        withUnsafeBytes(of: &little) { data.append(contentsOf: $0) }
        data.append(payload)
        return data
    }
}
