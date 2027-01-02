import CoreBluetooth
import Foundation
import Observation
import SitBreakCore

@Observable
@MainActor
final class MacUnlockClient: NSObject, MacUnlockTransport {
    enum ConnectionState: Equatable, Sendable {
        case idle, poweredOff, unauthorized, scanning, connecting, connected, outOfRange, writeFailed, unlocked, unpaired, versionMismatch

        var connectionLabel: String {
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
    }

    var state: ConnectionState = .idle {
        didSet { onStateChanged?() }
    }
    var macStatus: String? {
        didSet { onStateChanged?() }
    }
    var onBreakStarted: ((String) -> Void)?
    var onUnlocked: (() -> Void)?
    var onStateChanged: (() -> Void)?
    var onPaired: ((PairedMacCredential) -> Void)?
    var onPairingFailed: ((String) -> Void)?
    var onPairingCheck: ((String) -> Void)?
    var onCredentialInvalidated: (() -> Void)?

    var remoteStepTarget: Int?
    var remoteAPTResetEnabled: Bool?
    var remoteSitDuration: TimeInterval?
    var remoteHoldForMicrophone: Bool?
    var remoteShowLiveActivity: Bool?
    var remoteLiveSteps = 0
    var remotePhase: SitBreakPhase = .idle
    var microphoneInUse = false
    var pendingConfig = MacUnlockPendingConfig()
    var writes = SitBreakBLEWriteQueue()
    var pendingUnlocks = PendingUnlockQueue()
    var writeTimeoutTask: Task<Void, Never>?
    var remoteStatus: SitBreakBLEProtocol.StatusPayload?
    var walkUnlock = WalkUnlockIdentity()
    var labelTask: Task<Void, Never>?
    var labelGeneration = 0
    var lastAnnouncedBreakState: String?

    /// Still linked while an unlock write has succeeded or failed. `state` alone
    /// would look disconnected and the walk would ignore the Mac leaving the break.
    var isConnected: Bool {
        guard peripheral?.state == .connected else { return false }
        switch state {
        case .connected, .unlocked, .writeFailed:
            return true
        default:
            return false
        }
    }

    var breakDueAt: Date? {
        guard let remoteStatus, remoteStatus.countsDownLocally, let startedAt = remoteStatus.startedAt else {
            return nil
        }
        return Date(timeIntervalSince1970: startedAt + remoteStatus.sitDuration)
    }
    var didUnlock: Bool { state == .unlocked }
    var needsRetry: Bool { state == .outOfRange || state == .writeFailed }

    var connectionLabel: String { state.connectionLabel }

    var central: CBCentralManager?
    var peripheral: CBPeripheral?
    var unlockCharacteristic: CBCharacteristic?
    var statusCharacteristic: CBCharacteristic?
    var identityCharacteristic: CBCharacteristic?
    var challengeCharacteristic: CBCharacteristic?
    var pairingCharacteristic: CBCharacteristic?
    var credential: PairedMacCredential?
    /// Unpaired, and willing to bond when the Mac opens its window.
    var wantsPairing = false
    var protectedReadAttempts = 0
    var pairingPrivateKeyRaw: Data?
    var pairingPeerPublic: Data?
    var pairingPhoneNonce: Data?
    var pairingMacNonce: Data?
    var pairingStage: PairingWriteStage?
    var pairingPollTask: Task<Void, Never>?
    var identityRereadTask: Task<Void, Never>?
    var challengeNonce: Data?
    var writeCounter: UInt32 = 0
    var skippedPeripheralIDs: Set<UUID> = []
    var scannedIdentity: SitBreakIdentity?
    var pendingUnlock: Data? {
        get { writes.pendingUnlock }
        set { writes.pendingUnlock = newValue }
    }
    var pendingConfigPayload: Data? {
        get { writes.pendingConfig }
        set { writes.pendingConfig = newValue }
    }
    var peekOnly = false
    var keepAliveEnabled = false
    var shouldRetryMacLink: Bool {
        keepAliveEnabled || writes.hasPending || pendingUnlocks.isQueued
    }
    var scanTask: Task<Void, Never>?
    var didWriteUnlock = false

    static let restoreIdentifier = "sitbreak.watch.central"

    let serviceUUID = CBUUID(nsuuid: SitBreakBLEProtocol.serviceUUID)
    let unlockUUID = CBUUID(nsuuid: SitBreakBLEProtocol.unlockCharacteristicUUID)
    let statusUUID = CBUUID(nsuuid: SitBreakBLEProtocol.statusCharacteristicUUID)
    let identityUUID = CBUUID(nsuuid: SitBreakBLEProtocol.identityCharacteristicUUID)
    let challengeUUID = CBUUID(nsuuid: SitBreakBLEProtocol.challengeCharacteristicUUID)
    let pairingUUID = CBUUID(nsuuid: SitBreakBLEProtocol.pairingCharacteristicUUID)

    @MainActor
    override init() {
        super.init()
    }
}
