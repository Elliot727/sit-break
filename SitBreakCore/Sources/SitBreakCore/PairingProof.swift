import Foundation

/// GATT records for the pairing characteristic. Handshake crypto lives in `PairingHandshake`.
/// Prefixes start at 0x30 so protocol 2 builds fail cleanly.
public enum PairingProof {
    public static let failurePrefix: UInt8 = 0
    public static let commitPrefix: UInt8 = 0x30
    public static let revealPrefix: UInt8 = 0x31
    public static let offerPrefix: UInt8 = 0x32
    public static let pendingPrefix: UInt8 = 0x33
    public static let sealedPrefix: UInt8 = 0x34
    public static let deniedPrefix: UInt8 = 0x35

    public static let commitLength = 1 + PairingCommitment.length
    public static let revealLength = 1 + PairingHandshake.publicKeyLength + PairingHandshake.nonceLength
    public static let offerLength = 1 + PairingHandshake.publicKeyLength + PairingHandshake.nonceLength

    public static func encodeCommit(_ commitment: Data) -> Data {
        Data([commitPrefix]) + commitment
    }

    public static func decodeCommit(_ data: Data) throws -> Data {
        guard data.count == commitLength, data[0] == commitPrefix else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        return Data(data.dropFirst())
    }

    public static func encodeReveal(publicKey: Data, nonce: Data) -> Data {
        Data([revealPrefix]) + publicKey + nonce
    }

    public static func decodeReveal(_ data: Data) throws -> (publicKey: Data, nonce: Data) {
        guard data.count == revealLength, data[0] == revealPrefix else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        let rest = data.dropFirst()
        return (
            Data(rest.prefix(PairingHandshake.publicKeyLength)),
            Data(rest.suffix(PairingHandshake.nonceLength))
        )
    }

    public static func encodeOffer(publicKey: Data, nonce: Data) -> Data {
        Data([offerPrefix]) + publicKey + nonce
    }

    public static func decodeOffer(_ data: Data) throws -> (publicKey: Data, nonce: Data) {
        guard data.count == offerLength, data[0] == offerPrefix else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        let rest = data.dropFirst()
        return (
            Data(rest.prefix(PairingHandshake.publicKeyLength)),
            Data(rest.suffix(PairingHandshake.nonceLength))
        )
    }

    public static func encodePending() -> Data {
        Data([pendingPrefix])
    }

    public static func isPending(_ data: Data) -> Bool {
        data.count == 1 && data[0] == pendingPrefix
    }

    public static func encodeSealed(_ sealed: Data) -> Data {
        Data([sealedPrefix]) + sealed
    }

    public static func decodeSealed(_ data: Data) throws -> Data {
        guard data.count > 1, data[0] == sealedPrefix else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        return Data(data.dropFirst())
    }

    public static func encodeDenied() -> Data {
        Data([deniedPrefix])
    }

    public static func isDenied(_ data: Data) -> Bool {
        data.count == 1 && data[0] == deniedPrefix
    }

    public static func encodeFailure() -> Data {
        Data([failurePrefix])
    }
}
