@preconcurrency import CoreBluetooth
import Foundation
import Observation
import SitBreakCore

@Observable
@MainActor
final class MacUnlockClient: NSObject, MacUnlockTransport {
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
    }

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

    private(set) var remoteStepTarget: Int?
    private(set) var remoteAPTResetEnabled: Bool?
    private(set) var remoteSitDuration: TimeInterval?
    private(set) var remoteHoldForMicrophone: Bool?
    private var pendingSitMinutes: Int?
    private var pendingHoldForMicrophone: Bool?
    private(set) var remoteLiveSteps = 0
    private(set) var remotePhase: SitBreakPhase = .idle
    private(set) var microphoneInUse = false
    private var pendingConfigSteps: Int?
    private var pendingConfigAPT: Bool?
    var writes = SitBreakBLEWriteQueue()
    var writeTimeoutTask: Task<Void, Never>?
    private var remoteStatus: SitBreakBLEProtocol.StatusPayload?
    private var walkUnlock = WalkUnlockIdentity()
    private var labelTask: Task<Void, Never>?
    private var labelGeneration = 0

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

    var connectionLabel: String {
        switch state {
        case .idle: return "Mac idle"
        case .poweredOff: return "Bluetooth off"
        case .unauthorized: return "Bluetooth access denied"
        case .scanning: return "Looking for Mac…"
        case .connecting: return "Connecting…"
        case .connected: return "Mac connected"
        case .outOfRange: return "Mac out of range"
        case .writeFailed: return "Unlock not sent"
        case .unlocked: return "Unlock sent"
        }
    }

    var central: CBCentralManager?
    var peripheral: CBPeripheral?
    var unlockCharacteristic: CBCharacteristic?
    var statusCharacteristic: CBCharacteristic?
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

    @MainActor
    override init() {
        super.init()
    }

    func keepAlive() {
        peekOnly = false
        keepAliveEnabled = true
        startCentralAndScan(timeout: 30)
    }

    func peekStatusWhileOpen() {
        peekOnly = !keepAliveEnabled
        didWriteUnlock = false
        pendingUnlock = nil
        startCentralAndScan(timeout: 6)
    }

    func prepareForBreak() {
        peekOnly = false
        didWriteUnlock = false
        pendingUnlock = nil
        walkUnlock.attach(macPhase: remotePhase)
        startCentralAndScan(timeout: 20)
    }

    func sendUnlock(steps: Int, aptResetCompleted: Bool) {
        pendingUnlock = SitBreakBLEProtocol.encodeUnlock(
            .unlock(steps: steps, aptResetCompleted: aptResetCompleted, breakID: walkUnlock.unlockBreakID)
        )
        peekOnly = false
        flushPendingWrites()
    }

    func sendConfig(stepTarget: Int, aptResetEnabled: Bool, sitDurationMinutes: Int?, holdForMicrophone: Bool?) {
        pendingConfigSteps = stepTarget
        pendingConfigAPT = aptResetEnabled
        pendingSitMinutes = sitDurationMinutes
        pendingHoldForMicrophone = holdForMicrophone
        pendingConfig = SitBreakBLEProtocol.encodeConfig(
            .init(
                stepTarget: stepTarget,
                aptResetEnabled: aptResetEnabled,
                sitDurationMinutes: sitDurationMinutes,
                holdForMicrophone: holdForMicrophone
            )
        )
        flushPendingWrites()
    }

    func sendStartBreak() {
        writes.pendingEnd = nil
        writes.pendingStart = SitBreakBLEProtocol.encodeStart(.init())
        writes.startAttempts = 0
        flushPendingWrites()
    }

    func sendEndBreak() {
        writes.pendingStart = nil
        writes.pendingSteps = nil
        writes.pendingEnd = SitBreakBLEProtocol.encodeEnd()
        writes.startAttempts = 0
        flushPendingWrites()
    }

    func sendSteps(_ count: Int) {
        writes.pendingSteps = SitBreakBLEProtocol.encodeSteps(count)
        flushPendingWrites()
    }

    func sleep() {
        writes.clearAll()
        cancelWriteTimeout()
        peekOnly = false
        keepAliveEnabled = false
        walkUnlock.detach()
        tearDownRadio()
        clearRemoteStatus()
        state = .idle
    }

    func tearDownRadio() {
        scanTask?.cancel()
        scanTask = nil
        cancelWriteTimeout()
        writes.noteLinkReset()
        stopScan()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        peripheral = nil
        unlockCharacteristic = nil
        statusCharacteristic = nil
        central?.delegate = nil
        central = nil
    }

    func startCentralAndScan(timeout: TimeInterval) {
        scanTask?.cancel()
        if central == nil {
            central = CBCentralManager(
                delegate: self,
                queue: .main,
                options: [
                    CBCentralManagerOptionRestoreIdentifierKey: Self.restoreIdentifier,
                    CBCentralManagerOptionShowPowerAlertKey: true,
                ]
            )
        } else {
            scanIfPoweredOn()
        }
        scanTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(timeout))
            guard let self, !Task.isCancelled else { return }
            self.handleScanTimeout()
        }
    }

    func scanIfPoweredOn() {
        guard let central else { return }
        switch central.state {
        case .poweredOn:
            if peripheral?.state == .connected, statusCharacteristic != nil || unlockCharacteristic != nil {
                state = .connected
                flushPendingWrites()
                return
            }
            let known = central.retrieveConnectedPeripherals(withServices: [serviceUUID])
            if let first = known.first {
                stopScan()
                peripheral = first
                first.delegate = self
                state = .connecting
                if first.state == .connected {
                    first.discoverServices([serviceUUID])
                } else {
                    central.connect(first, options: nil)
                }
                return
            }
            state = .scanning
            central.scanForPeripherals(
                withServices: [serviceUUID],
                options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
            )
        case .poweredOff:
            state = .poweredOff
        case .unauthorized:
            state = .unauthorized
        default:
            break
        }
    }

    func handleScanTimeout() {
        scanTask = nil
        switch SitBreakBLEScanTimeout.decide(
            isConnected: state == .connected,
            isUnlocked: state == .unlocked,
            peekOnly: peekOnly,
            keepAliveEnabled: keepAliveEnabled
        ) {
        case .keepLink:
            return
        case .sleepAfterPeek:
            sleepAfterPeek()
            return
        case .giveUp:
            break
        }
        if state == .connecting, let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        stopScan()
        if peekOnly, !keepAliveEnabled {
            sleep()
            return
        }
        if state != .unlocked {
            state = .outOfRange
        }
        if keepAliveEnabled || writes.hasPending {
            startCentralAndScan(timeout: 30)
        }
    }

    func stopScan() {
        central?.stopScan()
    }

    func writePendingUnlock() {
        flushPendingWrites()
    }

    func flushPendingWrites() {
        guard !writes.isWriting else { return }
        guard let peripheral, peripheral.state == .connected, let unlockCharacteristic else {
            if writes.hasPending {
                startCentralAndScan(timeout: 20)
            }
            return
        }
        guard let next = writes.beginNext() else { return }
        peripheral.writeValue(next.payload, for: unlockCharacteristic, type: .withResponse)
        startWriteTimeout()
    }

    func finishWrite(failed: Bool) {
        cancelWriteTimeout()
        switch writes.finish(failed: failed) {
        case .idle:
            return
        case .unlockFailed:
            state = .writeFailed
        case .unlockSucceeded:
            didWriteUnlock = true
            state = .unlocked
            onUnlocked?()
            flushPendingWrites()
        case .succeeded:
            if state != .unlocked {
                state = .connected
            }
            flushPendingWrites()
        case .retry:
            flushPendingWrites()
        }
    }

    func noteDisconnectedWrite() {
        cancelWriteTimeout()
        writes.noteLinkReset()
    }

    private func startWriteTimeout() {
        writeTimeoutTask?.cancel()
        writeTimeoutTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(SitBreakBLEWriteQueue.writeResponseTimeout))
            guard let self, !Task.isCancelled else { return }
            self.handleWriteTimeout()
        }
    }

    private func cancelWriteTimeout() {
        writeTimeoutTask?.cancel()
        writeTimeoutTask = nil
    }

    func handleWriteTimeout() {
        writeTimeoutTask = nil
        guard writes.isWriting else { return }
        // Drop the characteristic first so flush cannot start another withResponse
        // write while cancelPeripheralConnection is still in flight.
        unlockCharacteristic = nil
        writes.abandonInFlight()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
    }

    func sleepAfterPeek() {
        guard !keepAliveEnabled else { return }
        tearDownRadio()
        state = .idle
    }

    func applyRestoredPeripherals(_ peripherals: [CBPeripheral]) {
        guard let first = peripherals.first else { return }
        peripheral = first
        first.delegate = self
        state = .connecting
        if first.state == .connected {
            first.discoverServices([serviceUUID])
        } else {
            central?.connect(first, options: nil)
        }
    }

    func applyStatus(_ payload: SitBreakBLEProtocol.StatusPayload) {
        if payload.stepTarget == pendingConfigSteps {
            pendingConfigSteps = nil
        }
        if payload.aptResetEnabled == pendingConfigAPT {
            pendingConfigAPT = nil
        }
        if pendingConfigSteps == nil, remoteStepTarget != payload.stepTarget {
            remoteStepTarget = payload.stepTarget
        }
        if pendingConfigAPT == nil, remoteAPTResetEnabled != payload.aptResetEnabled {
            remoteAPTResetEnabled = payload.aptResetEnabled
        }
        let sitMinutes = Int((payload.sitDuration / 60).rounded())
        if sitMinutes == pendingSitMinutes {
            pendingSitMinutes = nil
        }
        if pendingSitMinutes == nil {
            remoteSitDuration = payload.sitDuration
        }
        if payload.holdForMicrophone == pendingHoldForMicrophone {
            pendingHoldForMicrophone = nil
        }
        if pendingHoldForMicrophone == nil {
            remoteHoldForMicrophone = payload.holdForMicrophone
        }
        remoteLiveSteps = payload.liveSteps
        remotePhase = SitBreakPhase(rawValue: payload.state) ?? .idle
        walkUnlock.noteStatus(breakID: payload.breakID, phase: remotePhase)
        microphoneInUse = payload.microphoneInUse
        remoteStatus = payload
        let label = payload.companionLabel(at: Date())
        if macStatus != label {
            macStatus = label
        } else {
            onStateChanged?()
        }
        ensureLabelClock()
        let stateValue = payload.state
        let isBreak = stateValue == SitBreakPhase.activeBreak.rawValue
        if isBreak, lastAnnouncedBreakState != stateValue {
            lastAnnouncedBreakState = stateValue
            onBreakStarted?(stateValue)
        }
        if !isBreak {
            lastAnnouncedBreakState = nil
        }
    }

    func clearRemoteStatus() {
        remoteStatus = nil
        remoteLiveSteps = 0
        // Keep the last phase. A dropped link is not the Mac leaving the break.
        labelGeneration += 1
        labelTask?.cancel()
        labelTask = nil
        microphoneInUse = false
        macStatus = nil
        remoteStepTarget = nil
        remoteAPTResetEnabled = nil
        remoteSitDuration = nil
        remoteHoldForMicrophone = nil
        pendingSitMinutes = nil
        pendingHoldForMicrophone = nil
        // A dropped link is not "we already handled this break."
        lastAnnouncedBreakState = nil
    }

    private func ensureLabelClock() {
        guard remoteStatus?.countsDownLocally == true else {
            labelGeneration += 1
            labelTask?.cancel()
            labelTask = nil
            return
        }
        guard labelTask == nil else { return }
        labelGeneration += 1
        let generation = labelGeneration
        labelTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let fraction = Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1)
                let delay = fraction == 0 ? 1 : (1 - fraction)
                try? await Task.sleep(for: .seconds(delay))
                guard let self, !Task.isCancelled, self.labelGeneration == generation else { return }
                guard self.remoteStatus?.countsDownLocally == true else { break }
                let label = self.remoteStatus?.companionLabel(at: Date())
                if let label, self.macStatus != label {
                    self.macStatus = label
                }
            }
            guard let self, self.labelGeneration == generation else { return }
            self.labelTask = nil
        }
    }
}
