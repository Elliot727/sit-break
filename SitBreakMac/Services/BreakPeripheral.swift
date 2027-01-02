import CoreBluetooth
import Foundation
import os
import SitBreakCore

/// Advertises the SitBreak GATT service the whole time Bluetooth is on.
/// Companions read live phase and countdown from the status characteristic.
@MainActor
final class BreakPeripheral: NSObject, CBPeripheralManagerDelegate, BreakAdvertising {
    var onUnlock: ((SitBreakBLEProtocol.UnlockPayload) -> Bool)?
    var onConfig: ((SitBreakBLEProtocol.ConfigPayload) -> Void)?
    var onStart: (() -> Void)?
    var onEnd: (() -> Void)?
    var onSteps: ((Int) -> Void)?
    var onRadioChange: ((String?) -> Void)?
    var onPhoneLink: ((Bool) -> Void)?
    private var linkedCentrals: Set<UUID> = []

    private var manager: CBPeripheralManager!
    private var unlockCharacteristic: CBMutableCharacteristic?
    private var statusCharacteristic: CBMutableCharacteristic?
    private var identityCharacteristic: CBMutableCharacteristic?
    private var challengeCharacteristic: CBMutableCharacteristic?
    private var pairingCharacteristic: CBMutableCharacteristic?
    private var serviceReady = false
    private var lastStatus = Data()
    private var statusNeedsPush = false
    private let log = Logger(subsystem: "com.madebyelliot.SitBreak", category: "ble")
    /// CoreBluetooth write callbacks are `nonisolated`. The ATT response uses this
    /// snapshot so `CBATTRequest` never leaves the callback.
    nonisolated let writePolicy = OSAllocatedUnfairLock(initialState: MacBLEWritePolicy())
    nonisolated let statusBytes = OSAllocatedUnfairLock(initialState: Data())
    nonisolated let auth = OSAllocatedUnfairLock(
        initialState: PeripheralAuthState(macID: UUID(), secret: Data(), secretEpoch: 1)
    )

    @MainActor
    override init() {
        super.init()
        let record = MacIdentityStore.loadOrCreate()
        auth.withLock { $0.apply(record) }
        manager = CBPeripheralManager(delegate: self, queue: .main)
    }

    func sync(status: SitBreakBLEProtocol.StatusPayload) {
        let encoded = SitBreakBLEProtocol.encodeStatus(status)
        if encoded != lastStatus {
            lastStatus = encoded
            statusBytes.withLock { $0 = encoded }
            pushStatus()
        }
        startAdvertisingIfReady()
    }

    func noteWritePolicy(_ policy: MacBLEWritePolicy) {
        writePolicy.withLock { $0 = policy }
    }

    func beginPairing() {
        auth.withLock { state in
            state.pairing.begin(now: Date())
        }
        log.info("Pairing window opened")
    }

    func forgetPairedDevices() {
        let current = auth.withLock { MacIdentityRecord(macID: $0.macID, secret: $0.secret, secretEpoch: $0.secretEpoch) }
        let rotated = MacIdentityStore.rotateSecret(current)
        auth.withLock { $0.apply(rotated) }
        log.info("Paired devices forgotten")
    }

    func pairingPresentation(now: Date) -> MacPairingPresentation {
        auth.withLock { state in
            state.pairing.refresh(now: now)
            return state.presentation(now: now)
        }
    }

    func recoverAfterWake() {
        if manager.state == .poweredOn {
            // After sleep the manager can stay `.poweredOn` with a dead GATT
            // service while `serviceReady` is still true. Rebuild, then advertise.
            rebuildService()
        } else {
            handleManagerState()
        }
    }

    nonisolated func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        Task { @MainActor in
            self.handleManagerState()
        }
    }

    nonisolated func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        let message = error?.localizedDescription
        Task { @MainActor in
            self.didAddService(errorMessage: message)
        }
    }

    nonisolated func peripheralManager(
        _ peripheral: CBPeripheralManager,
        central: CBCentral,
        didSubscribeTo characteristic: CBCharacteristic
    ) {
        let id = central.identifier
        Task { @MainActor in
            self.notePhoneLink(id, subscribed: true)
            self.pushStatus()
        }
    }

    nonisolated func peripheralManager(
        _ peripheral: CBPeripheralManager,
        central: CBCentral,
        didUnsubscribeFrom characteristic: CBCharacteristic
    ) {
        let id = central.identifier
        auth.withLock { $0.drop(id) }
        Task { @MainActor in
            self.notePhoneLink(id, subscribed: false)
        }
    }

    nonisolated func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
        Task { @MainActor in
            if self.statusNeedsPush {
                self.pushStatus()
            }
        }
    }

    nonisolated func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        var events: [MacBLEWriteEvent] = []
        for request in requests {
            let result = handleWrite(request, on: peripheral)
            if let event = result {
                events.append(event)
            }
        }
        if !events.isEmpty {
            Task { @MainActor in
                self.dispatch(events)
            }
        }
    }

    nonisolated func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        handleRead(request, on: peripheral)
    }

    private func dispatch(_ events: [MacBLEWriteEvent]) {
        for event in events {
            switch event {
            case .unlock(let payload):
                _ = onUnlock?(payload)
            case .config(let payload):
                onConfig?(payload)
            case .start:
                onStart?()
            case .end:
                onEnd?()
            case .steps(let count):
                onSteps?(count)
            }
        }
    }

    private func didAddService(errorMessage: String?) {
        if let errorMessage {
            log.error("Add service failed: \(errorMessage, privacy: .public)")
            serviceReady = false
            return
        }
        serviceReady = true
        log.info("SitBreak service ready")
        startAdvertisingIfReady()
        pushStatus()
    }

    private func notePhoneLink(_ central: UUID, subscribed: Bool) {
        if subscribed {
            linkedCentrals.insert(central)
        } else {
            linkedCentrals.remove(central)
        }
        onPhoneLink?(!linkedCentrals.isEmpty)
    }

    private func handleManagerState() {
        log.info("Bluetooth state \(self.manager.state.rawValue)")
        if manager.state == .poweredOn {
            onRadioChange?(nil)
            rebuildService()
        } else {
            serviceReady = false
            linkedCentrals.removeAll()
            onPhoneLink?(false)
            if manager.isAdvertising {
                manager.stopAdvertising()
            }
            switch manager.state {
            case .poweredOff:
                onRadioChange?("Bluetooth is off")
            case .unauthorized:
                onRadioChange?("Bluetooth is blocked")
            case .unsupported:
                onRadioChange?("No Bluetooth on this Mac")
            default:
                onRadioChange?("Bluetooth is unavailable")
            }
        }
    }

    private func rebuildService() {
        guard manager.state == .poweredOn else { return }
        serviceReady = false
        manager.removeAllServices()

        let unlock = CBMutableCharacteristic(
            type: CBUUID(nsuuid: SitBreakBLEProtocol.unlockCharacteristicUUID),
            properties: [.write],
            value: nil,
            permissions: [.writeable, .writeEncryptionRequired]
        )
        let status = CBMutableCharacteristic(
            type: CBUUID(nsuuid: SitBreakBLEProtocol.statusCharacteristicUUID),
            properties: [.read, .notify],
            value: nil,
            permissions: [.readable]
        )
        let identity = CBMutableCharacteristic(
            type: CBUUID(nsuuid: SitBreakBLEProtocol.identityCharacteristicUUID),
            properties: [.read],
            value: nil,
            permissions: [.readable]
        )
        let challenge = CBMutableCharacteristic(
            type: CBUUID(nsuuid: SitBreakBLEProtocol.challengeCharacteristicUUID),
            properties: [.read],
            value: nil,
            permissions: [.readable, .readEncryptionRequired]
        )
        let pairing = CBMutableCharacteristic(
            type: CBUUID(nsuuid: SitBreakBLEProtocol.pairingCharacteristicUUID),
            properties: [.write, .read],
            value: nil,
            permissions: [.readable, .readEncryptionRequired, .writeable, .writeEncryptionRequired]
        )
        unlockCharacteristic = unlock
        statusCharacteristic = status
        identityCharacteristic = identity
        challengeCharacteristic = challenge
        pairingCharacteristic = pairing

        let service = CBMutableService(
            type: CBUUID(nsuuid: SitBreakBLEProtocol.serviceUUID),
            primary: true
        )
        service.characteristics = [unlock, status, identity, challenge, pairing]
        manager.add(service)
    }

    /// Service UUID only. A local name plus a 128-bit UUID overflows the 31-byte advert
    /// and iOS then never sees the service it is scanning for. Mac ID lives on identity.
    private func startAdvertisingIfReady() {
        guard serviceReady, manager.state == .poweredOn, !manager.isAdvertising else { return }
        manager.startAdvertising([
            CBAdvertisementDataServiceUUIDsKey: [CBUUID(nsuuid: SitBreakBLEProtocol.serviceUUID)],
        ])
        log.info("Advertising SitBreak service")
    }

    private func pushStatus() {
        guard let statusCharacteristic, manager.state == .poweredOn, !lastStatus.isEmpty else { return }
        let sent = manager.updateValue(lastStatus, for: statusCharacteristic, onSubscribedCentrals: nil)
        statusNeedsPush = !sent
    }
}

enum MacBLEWriteEvent: Sendable {
    case unlock(SitBreakBLEProtocol.UnlockPayload)
    case config(SitBreakBLEProtocol.ConfigPayload)
    case start
    case end
    case steps(Int)
}
