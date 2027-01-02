import CoreBluetooth
import Foundation
import Observation
import SitBreakCore

@Observable
@MainActor
final class MacUnlockClient: NSObject, MacUnlockTransport {
    static let restoreIdentifier = "sitbreak.ios.central"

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
    var configEcho = MacUnlockPendingConfig()
    var writes = SitBreakBLEWriteQueue()
    var pendingUnlocks = PendingUnlockQueue()
    let writeTimeout = BLEWriteTimeout()
    var remoteStatus: SitBreakBLEProtocol.StatusPayload?
    var walkUnlock = WalkUnlockIdentity()
    let labelClock = MacStatusLabelClock()

    /// Still linked while an unlock write has succeeded or failed. `state` alone
    /// would look disconnected and the walk would ignore the Mac leaving the break.
    var isConnected: Bool {
        guard peripheral?.state == .connected else { return false }
        return state.staysLinkedWhenPeripheralConnected
    }

    var breakDueAt: Date? {
        guard let remoteStatus, remoteStatus.countsDownLocally, let startedAt = remoteStatus.startedAt else {
            return nil
        }
        return Date(timeIntervalSince1970: startedAt + remoteStatus.sitDuration)
    }
    var didUnlock: Bool { state.didUnlock }
    var needsRetry: Bool { state.needsRetry }

    var connectionLabel: String { state.label }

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
    var pendingConfig: Data? {
        get { writes.pendingConfig }
        set { writes.pendingConfig = newValue }
    }
    var peekOnly = false
    var keepAliveEnabled = false
    var scanTask: Task<Void, Never>?
    var didWriteUnlock = false
    var lastAnnouncedBreakState: String?

    let serviceUUID = CBUUID(nsuuid: SitBreakBLEProtocol.serviceUUID)
    let unlockUUID = CBUUID(nsuuid: SitBreakBLEProtocol.unlockCharacteristicUUID)
    let statusUUID = CBUUID(nsuuid: SitBreakBLEProtocol.statusCharacteristicUUID)
    let identityUUID = CBUUID(nsuuid: SitBreakBLEProtocol.identityCharacteristicUUID)
    let challengeUUID = CBUUID(nsuuid: SitBreakBLEProtocol.challengeCharacteristicUUID)
    let pairingUUID = CBUUID(nsuuid: SitBreakBLEProtocol.pairingCharacteristicUUID)

    @MainActor
    override init() {
        super.init()
        credential = PairingCredentialStore.load()
        rehydrateQueuedUnlock()
        resumeRadioIfUnlockQueued()
    }
}
