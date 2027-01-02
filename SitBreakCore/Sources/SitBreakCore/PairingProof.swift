import Foundation

/// GATT records for the pairing characteristic. Handshake crypto lives in `PairingHandshake`.
public enum PairingProof {
    public static let offerPrefix: UInt8 = 2
    public static let sealedPrefix: UInt8 = 1
    public static let failurePrefix: UInt8 = 0
    public static let writeLength = 1 + PairingHandshake.publicKeyLength + PairingHandshake.confirmLength

    public static func encodeOffer(publicKey: Data) -> Data {
        guard publicKey.count == PairingHandshake.publicKeyLength else {
            return Data([failurePrefix])
        }
        return Data([offerPrefix]) + publicKey
    }

    public static func decodeOffer(_ data: Data) throws -> Data {
        guard data.count == 1 + PairingHandshake.publicKeyLength, data[0] == offerPrefix else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        return data.dropFirst()
    }

    public static func encodeWrite(phonePublicKey: Data, confirm: Data) -> Data {
        Data([SitBreakBLEProtocol.Kind.pair.rawValue]) + phonePublicKey + confirm
    }

    public static func decodeWrite(_ data: Data) throws -> (phonePublicKey: Data, confirm: Data) {
        guard data.count == writeLength, data[0] == SitBreakBLEProtocol.Kind.pair.rawValue else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        let rest = data.dropFirst()
        let phonePublicKey = Data(rest.prefix(PairingHandshake.publicKeyLength))
        let confirm = Data(rest.suffix(PairingHandshake.confirmLength))
        return (phonePublicKey, confirm)
    }

    public static func encodeSealed(_ sealed: Data) -> Data {
        Data([sealedPrefix]) + sealed
    }

    public static func encodeFailure() -> Data {
        Data([failurePrefix])
    }

    public static func decodeSealed(_ data: Data) throws -> Data {
        guard data.count > 1, data[0] == sealedPrefix else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        return data.dropFirst()
    }
}
