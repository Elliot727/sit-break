import Foundation

/// Shared CoreBluetooth identifiers and a compact binary codec.
/// Import CoreBluetooth only in the Mac, iPhone, and Watch apps.
///
/// Stable UUIDs (SitBreak v1, locked with the Watch companion — do not change):
/// - Service: `A15B1701-5B17-4AE0-9A4E-53495442524B`
/// - Command characteristic (companions write): `A15B1702-5B17-4AE0-9A4E-53495442524B`
/// - Status characteristic (Mac notifies): `A15B1703-5B17-4AE0-9A4E-53495442524B`
///
/// Every packet starts with a kind byte: status 1, start 2, unlock 3, config 4, end 5, steps 6.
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
    public static let serviceUUIDString = "A15B1701-5B17-4AE0-9A4E-53495442524B"
    public static let unlockCharacteristicUUIDString = "A15B1702-5B17-4AE0-9A4E-53495442524B"
    public static let statusCharacteristicUUIDString = "A15B1703-5B17-4AE0-9A4E-53495442524B"

    /// SitBreak GATT service advertised by the Mac while a break is active.
    public static let serviceUUID = UUID(uuidString: serviceUUIDString)!
    /// Watch writes an `UnlockPayload` here (`CBCharacteristicWriteWithResponse`).
    public static let unlockCharacteristicUUID = UUID(uuidString: unlockCharacteristicUUIDString)!
    /// Mac may notify lock/break status; Watch reads while the app is open.
    public static let statusCharacteristicUUID = UUID(uuidString: statusCharacteristicUUIDString)!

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
    }
}

public typealias UnlockPayload = SitBreakBLEProtocol.UnlockPayload
public typealias StatusPayload = SitBreakBLEProtocol.StatusPayload
