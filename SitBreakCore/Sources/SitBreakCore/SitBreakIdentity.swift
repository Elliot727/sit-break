import Foundation

/// Readable GATT identity. Status stays on its own characteristic and never carries the secret.
public struct SitBreakIdentity: Equatable, Sendable {
    public var protocolVersion: UInt8
    public var pairingMode: Bool
    public var macID: UUID
    public var secretEpoch: UInt16

    public static let wireLength = 20
    public static let pairingModeFlag: UInt8 = 0x01

    public init(protocolVersion: UInt8, pairingMode: Bool, macID: UUID, secretEpoch: UInt16) {
        self.protocolVersion = protocolVersion
        self.pairingMode = pairingMode
        self.macID = macID
        self.secretEpoch = secretEpoch
    }

    public func encode() -> Data {
        var flags: UInt8 = 0
        if pairingMode { flags |= Self.pairingModeFlag }
        var data = Data([protocolVersion, flags])
        data.append(macID.sitBreakBytes)
        data.append(UInt8(secretEpoch & 0xFF))
        data.append(UInt8((secretEpoch >> 8) & 0xFF))
        return data
    }

    public static func decode(_ data: Data) throws -> SitBreakIdentity {
        guard data.count == wireLength else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        guard let macID = UUID(sitBreakBytes: data.subdata(in: 2..<18)) else {
            throw SitBreakBLEProtocol.CodecError.malformed
        }
        let epoch = UInt16(data[18]) | (UInt16(data[19]) << 8)
        return SitBreakIdentity(
            protocolVersion: data[0],
            pairingMode: data[1] & Self.pairingModeFlag != 0,
            macID: macID,
            secretEpoch: epoch
        )
    }
}

public enum ProtocolCompatibility: Equatable, Sendable {
    case compatible
    case mismatch

    public static func check(found: UInt8?) -> ProtocolCompatibility {
        guard let found, found == SitBreakBLEProtocol.protocolVersion else {
            return .mismatch
        }
        return .compatible
    }
}
