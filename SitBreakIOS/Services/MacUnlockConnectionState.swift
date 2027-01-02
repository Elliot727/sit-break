import Foundation
import SitBreakCore

extension MacUnlockClient {
    enum ConnectionState: Equatable, Sendable {
        case idle
        case poweredOff
        case unauthorized
        case scanning
        case connecting
        case connected
        case outOfRange
        case writeFailed
        case unlocked
        case unpaired
        case versionMismatch

        var label: String {
            switch self {
            case .idle: return "Mac idle"
            case .poweredOff: return "Bluetooth off"
            case .unauthorized: return "Bluetooth access denied"
            case .scanning: return "Looking for Mac…"
            case .connecting: return "Connecting…"
            case .connected: return "Mac connected"
            case .outOfRange: return "Mac out of range"
            case .writeFailed: return "Unlock not sent"
            case .unlocked: return "Unlock sent"
            case .unpaired: return CompanionPairingCopy.unpaired
            case .versionMismatch: return CompanionPairingCopy.updateAll
            }
        }

        /// GATT is up and the walk should still listen for Mac phase changes.
        var staysLinkedWhenPeripheralConnected: Bool {
            switch self {
            case .connected, .unlocked, .writeFailed:
                return true
            default:
                return false
            }
        }

        var didUnlock: Bool { self == .unlocked }
        var needsRetry: Bool { self == .outOfRange || self == .writeFailed }
    }
}
