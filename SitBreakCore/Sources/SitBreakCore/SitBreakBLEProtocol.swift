import Foundation

/// Shared CoreBluetooth identifiers and a compact binary codec.
/// Import CoreBluetooth only in the Mac, iPhone, and Watch apps.
///
/// Stable UUIDs (SitBreak v1 command/status, plus v2 identity):
/// - Service: `A15B1701-5B17-4AE0-9A4E-53495442524B`
/// - Command characteristic (companions write): `A15B1702-5B17-4AE0-9A4E-53495442524B`
/// - Status characteristic (Mac notifies): `A15B1703-5B17-4AE0-9A4E-53495442524B`
/// - Identity (read): `A15B1704-5B17-4AE0-9A4E-53495442524B`
/// - Challenge nonce (read): `A15B1705-5B17-4AE0-9A4E-53495442524B`
/// - Pairing (write/read): `A15B1706-5B17-4AE0-9A4E-53495442524B`
///
/// Protocol version 3. Companions that cannot read identity must show
/// `CompanionPairingCopy.updateAll` instead of talking to the Mac.
/// Command writes are `payload || counter32 || HMAC-SHA256 tag[8]` and still
/// fit the 20-byte default ATT payload (unlock is 18 bytes sealed).
/// Pairing is commit-then-reveal plus a 6-digit SAS, then X25519 + AES-GCM
/// after Allow. The pairing characteristic is open so the check number can
/// appear on both screens. A menu-bar Mac does not present the system bond
/// sheet. Pairing records need the negotiated MTU.
/// Pairing writes use kind 7. Status stays 19 bytes and never carries the secret.
///
/// Every packet starts with a kind byte: status 1, start 2, unlock 3, config 4, end 5, steps 6, pair 7.
/// Default ATT MTU is 23, minus 3 bytes of opcode and handle, so a value is at most 20 bytes.
/// Status is 19 bytes (17 plus a little-endian `UInt16 breakID`). While the sit clock is running
/// it carries `startedAt` (unix seconds). Companions compute the countdown from that anchor.
/// `liveSteps` is the walking progress the other companion should show.
/// Status flags: pause `0x01`, APT `0x02`, mic in use `0x04`, hold-for-mic `0x08`,
/// hide Live Activity `0x10` (unset means show, so older packets keep today's default).
/// Unlock is 6 bytes (4 plus `UInt16 breakID`). A delayed unlock must name the Mac's current break.
///
/// Payload types live in `SitBreakBLEPayloads.swift`; encode/decode in `SitBreakBLECodec.swift`.
public enum SitBreakBLEProtocol {
    public static let protocolVersion: UInt8 = 3
    public static let challengeLength = 16

    public static let serviceUUIDString = "A15B1701-5B17-4AE0-9A4E-53495442524B"
    public static let unlockCharacteristicUUIDString = "A15B1702-5B17-4AE0-9A4E-53495442524B"
    public static let statusCharacteristicUUIDString = "A15B1703-5B17-4AE0-9A4E-53495442524B"
    public static let identityCharacteristicUUIDString = "A15B1704-5B17-4AE0-9A4E-53495442524B"
    public static let challengeCharacteristicUUIDString = "A15B1705-5B17-4AE0-9A4E-53495442524B"
    public static let pairingCharacteristicUUIDString = "A15B1706-5B17-4AE0-9A4E-53495442524B"

    /// SitBreak GATT service advertised by the Mac while a break is active.
    public static let serviceUUID = UUID(uuidString: serviceUUIDString)!
    /// Watch writes an `UnlockPayload` here (`CBCharacteristicWriteWithResponse`).
    public static let unlockCharacteristicUUID = UUID(uuidString: unlockCharacteristicUUIDString)!
    /// Mac may notify lock/break status; Watch reads while the app is open.
    public static let statusCharacteristicUUID = UUID(uuidString: statusCharacteristicUUIDString)!
    public static let identityCharacteristicUUID = UUID(uuidString: identityCharacteristicUUIDString)!
    public static let challengeCharacteristicUUID = UUID(uuidString: challengeCharacteristicUUIDString)!
    public static let pairingCharacteristicUUID = UUID(uuidString: pairingCharacteristicUUIDString)!

    public static let unlockCommand = "UNLOCK"
    public static let configCommand = "CONFIG"
    public static let startCommand = "START"

    public enum Kind: UInt8, Sendable {
        case status = 1
        case start = 2
        case unlock = 3
        case config = 4
        case end = 5
        case steps = 6
        case pair = 7
    }
}

public typealias UnlockPayload = SitBreakBLEProtocol.UnlockPayload
public typealias StatusPayload = SitBreakBLEProtocol.StatusPayload
