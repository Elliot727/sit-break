import CryptoKit
import Foundation

/// X25519 pairing so the 6-digit code is not a BLE-visible verifier.
///
/// A sniffer that only has the public keys, confirm tag, and sealed secret
/// cannot try codes offline: the tag and wrap key come from the DH shared
/// secret. CryptoKit has no SPAKE2; an active GATT proxy that splits the
/// handshake can still brute-force the code against its own DH. Residual
/// risk is proximity, the 2-minute window, and five tries.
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
        code: PairingCode,
        macID: UUID,
        nonce: Data
    ) throws -> Data {
        let key = try derivedKey(
            privateKey: privateKey,
            peerPublic: peerPublic,
            macID: macID,
            info: "sitbreak-confirm-v2"
        )
        let mac = HMAC<SHA256>.authenticationCode(
            for: confirmMessage(code: code, nonce: nonce),
            using: key
        )
        return Data(mac.prefix(confirmLength))
    }

    public static func verifyConfirm(
        privateKey: Curve25519.KeyAgreement.PrivateKey,
        peerPublic: Data,
        confirm: Data,
        code: PairingCode,
        macID: UUID,
        nonce: Data
    ) -> Bool {
        guard let expected = try? confirmTag(
            privateKey: privateKey,
            peerPublic: peerPublic,
            code: code,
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

    private static func confirmMessage(code: PairingCode, nonce: Data) -> Data {
        var data = nonce
        data.append(contentsOf: Data(code.digits.utf8))
        return data
    }
}
