import CryptoKit
import Foundation

/// SHA-256 commitment to a phone public key and nonce, sent before the Mac reveals.
public enum PairingCommitment {
    public static let length = 32

    public static func make(publicKey: Data, nonce: Data) -> Data {
        var material = publicKey
        material.append(nonce)
        return Data(SHA256.hash(data: material))
    }

    public static func verify(_ commitment: Data, publicKey: Data, nonce: Data) -> Bool {
        SecureCompare.equal(commitment, make(publicKey: publicKey, nonce: nonce))
    }
}
