import CryptoKit
import Foundation

/// Code → short-lived BLE proof and a wrap key for the long-term secret.
public enum PairingProof {
    public static let proofLength = 16
    public static let wrapLength = 16

    public static func make(code: PairingCode, macID: UUID, nonce: Data) -> Data {
        let key = derivationKey(code: code, macID: macID, info: "sitbreak-proof-v2")
        let mac = HMAC<SHA256>.authenticationCode(for: nonce, using: key)
        return Data(mac.prefix(proofLength))
    }

    public static func verify(proof: Data, code: PairingCode, macID: UUID, nonce: Data) -> Bool {
        SecureCompare.equal(proof, make(code: code, macID: macID, nonce: nonce))
    }

    public static func wrapSecret(_ secret: Data, code: PairingCode, macID: UUID, nonce: Data) -> Data {
        xor(secret, wrapMask(code: code, macID: macID, nonce: nonce))
    }

    public static func unwrapSecret(_ wrapped: Data, code: PairingCode, macID: UUID, nonce: Data) -> Data {
        xor(wrapped, wrapMask(code: code, macID: macID, nonce: nonce))
    }

    public static func encodeWrite(proof: Data) -> Data {
        Data([SitBreakBLEProtocol.Kind.pair.rawValue]) + proof
    }

    public static func decodeWrite(_ data: Data) throws -> Data {
        guard data.count == 1 + proofLength, data[0] == SitBreakBLEProtocol.Kind.pair.rawValue else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        return data.dropFirst()
    }

    public static func encodeResult(success: Bool, wrappedSecret: Data) -> Data {
        if success, wrappedSecret.count == wrapLength {
            return Data([1]) + wrappedSecret
        }
        return Data([0])
    }

    public static func decodeResult(_ data: Data) throws -> Data {
        guard data.count >= 1 else { throw SitBreakBLEProtocol.CodecError.malformed }
        guard data[0] == 1, data.count == 1 + wrapLength else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        return data.dropFirst()
    }

    private static func wrapMask(code: PairingCode, macID: UUID, nonce: Data) -> Data {
        let key = derivationKey(code: code, macID: macID, info: "sitbreak-wrap-v2")
        var material = Data("wrap".utf8)
        material.append(nonce)
        let mac = HMAC<SHA256>.authenticationCode(for: material, using: key)
        return Data(mac.prefix(wrapLength))
    }

    private static func derivationKey(code: PairingCode, macID: UUID, info: String) -> SymmetricKey {
        HKDF<SHA256>.deriveKey(
            inputKeyMaterial: SymmetricKey(data: Data(code.digits.utf8)),
            salt: macID.sitBreakBytes,
            info: Data(info.utf8),
            outputByteCount: 32
        )
    }

    private static func xor(_ lhs: Data, _ rhs: Data) -> Data {
        let count = min(lhs.count, rhs.count)
        var out = Data(count: count)
        for index in 0..<count {
            out[index] = lhs[index] ^ rhs[index]
        }
        return out
    }
}
