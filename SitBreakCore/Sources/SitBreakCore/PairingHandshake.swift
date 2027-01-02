import CryptoKit
import Foundation

/// Wraps the Mac secret after match-and-approve. Challenge and command writes
/// stay HMAC-authenticated so a Watch that inherited the secret over
/// WatchConnectivity can talk without a Bluetooth bond.
public enum PairingHandshake {
    public static let publicKeyLength = 32
    public static let nonceLength = 16

    public static func makePrivateKey() -> Curve25519.KeyAgreement.PrivateKey {
        Curve25519.KeyAgreement.PrivateKey()
    }

    public static func makeNonce() -> Data {
        SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
    }

    public static func publicKey(_ privateKey: Curve25519.KeyAgreement.PrivateKey) -> Data {
        privateKey.publicKey.rawRepresentation
    }

    public static func privateKey(raw: Data) throws -> Curve25519.KeyAgreement.PrivateKey {
        try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw)
    }

    public static func wrapAAD(macNonce: Data, phoneNonce: Data) -> Data {
        macNonce + phoneNonce
    }

    public static func sealSecret(
        _ secret: Data,
        privateKey: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Data,
        macID: UUID,
        macNonce: Data,
        phoneNonce: Data
    ) throws -> Data {
        let key = try derivedKey(
            privateKey: privateKey,
            peerPublic: peerPublic,
            macID: macID
        )
        let box = try AES.GCM.seal(secret, using: key, authenticating: wrapAAD(macNonce: macNonce, phoneNonce: phoneNonce))
        guard let combined = box.combined else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        return combined
    }

    public static func openSecret(
        _ sealed: Data,
        privateKey: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Data,
        macID: UUID,
        macNonce: Data,
        phoneNonce: Data
    ) throws -> Data {
        let key = try derivedKey(
            privateKey: privateKey,
            peerPublic: peerPublic,
            macID: macID
        )
        let box = try AES.GCM.SealedBox(combined: sealed)
        return try AES.GCM.open(box, using: key, authenticating: wrapAAD(macNonce: macNonce, phoneNonce: phoneNonce))
    }

    private static func derivedKey(
        privateKey: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Data,
        macID: UUID
    ) throws -> SymmetricKey {
        let peer = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: peerPublic)
        let shared = try privateKey.sharedSecretFromKeyAgreement(with: peer)
        return shared.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: macID.sitBreakBytes,
            sharedInfo: Data("sitbreak-wrap-v3".utf8),
            outputByteCount: 32
        )
    }
}
