import CryptoKit
import Foundation

/// Wraps the Mac secret for a companion that has already bonded.
///
/// The bond is the system Bluetooth pairing triggered by encryption-required
/// characteristics. There is no app code. The confirm tag only checks that the
/// public key in the write matches the private key that can open the secret.
public enum PairingHandshake {
    public static let publicKeyLength = 32
    public static let confirmLength = 16

    public static func makePrivateKey() -> Curve25519.KeyAgreement.PrivateKey {
        Curve25519.KeyAgreement.PrivateKey()
    }

    public static func publicKey(_ privateKey: Curve25519.KeyAgreement.PrivateKey) -> Data {
        privateKey.publicKey.rawRepresentation
    }

    public static func privateKey(raw: Data) throws -> Curve25519.KeyAgreement.PrivateKey {
        try Curve25519.KeyAgreement.PrivateKey(rawRepresentation: raw)
    }

    public static func confirmTag(
        privateKey: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Data,
        macID: UUID,
        nonce: Data
    ) throws -> Data {
        let key = try derivedKey(
            privateKey: privateKey,
            peerPublic: peerPublic,
            macID: macID,
            info: "sitbreak-confirm-v3"
        )
        let mac = HMAC<SHA256>.authenticationCode(for: nonce, using: key)
        return Data(mac.prefix(confirmLength))
    }

    public static func verifyConfirm(
        privateKey: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Data,
        confirm: Data,
        macID: UUID,
        nonce: Data
    ) -> Bool {
        guard let expected = try? confirmTag(
            privateKey: privateKey,
            peerPublic: peerPublic,
            macID: macID,
            nonce: nonce
        ) else {
            return false
        }
        return SecureCompare.equal(confirm, expected)
    }

    public static func sealSecret(
        _ secret: Data,
        privateKey: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Data,
        macID: UUID,
        nonce: Data
    ) throws -> Data {
        let key = try derivedKey(
            privateKey: privateKey,
            peerPublic: peerPublic,
            macID: macID,
            info: "sitbreak-wrap-v2"
        )
        let box = try AES.GCM.seal(secret, using: key, authenticating: nonce)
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
        nonce: Data
    ) throws -> Data {
        let key = try derivedKey(
            privateKey: privateKey,
            peerPublic: peerPublic,
            macID: macID,
            info: "sitbreak-wrap-v2"
        )
        let box = try AES.GCM.SealedBox(combined: sealed)
        return try AES.GCM.open(box, using: key, authenticating: nonce)
    }

    public static func sealKey(
        privateKey: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Data,
        macID: UUID
    ) throws -> SymmetricKey {
        try derivedKey(
            privateKey: privateKey,
            peerPublic: peerPublic,
            macID: macID,
            info: "sitbreak-wrap-v2"
        )
    }

    private static func derivedKey(
        privateKey: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Data,
        macID: UUID,
        info: String
    ) throws -> SymmetricKey {
        let peer = try Curve25519.KeyAgreement.PublicKey(rawRepresentation: peerPublic)
        let shared = try privateKey.sharedSecretFromKeyAgreement(with: peer)
        return shared.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: macID.sitBreakBytes,
            sharedInfo: Data(info.utf8),
            outputByteCount: 32
        )
    }
}
