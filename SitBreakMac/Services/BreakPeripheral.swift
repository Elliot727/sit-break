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
    private var serviceReady = false
    private var lastStatus = Data()
    private var statusNeedsPush = false
    private let log = Logger(subsystem: "com.madebyelliot.SitBreak", category: "ble")
    /// CoreBluetooth write callbacks are `nonisolated`. The ATT response uses this
    /// snapshot so `CBATTRequest` never leaves the callback.
    nonisolated private let writePolicy = OSAllocatedUnfairLock(initialState: MacBLEWritePolicy())
    nonisolated private let statusBytes = OSAllocatedUnfairLock(initialState: Data())

    @MainActor
    override init() {
        super.init()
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

    func recoverAfterWake() {
        if manager.state == .poweredOn {
            if !serviceReady {
                rebuildService()
            } else {
                if manager.isAdvertising {
                    manager.stopAdvertising()
                }
                startAdvertisingIfReady()
                pushStatus()
            }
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
            guard request.characteristic.uuid == CBUUID(nsuuid: SitBreakBLEProtocol.unlockCharacteristicUUID) else {
                peripheral.respond(to: request, withResult: .requestNotSupported)
                continue
            }
            let data = request.value ?? Data()
            guard let kind = data.first, let packet = SitBreakBLEProtocol.Kind(rawValue: kind) else {
                peripheral.respond(to: request, withResult: .requestNotSupported)
                continue
            }
            switch packet {
            case .unlock:
                if let payload = try? SitBreakBLEProtocol.decodeUnlock(data) {
                    let accepted = writePolicy.withLock { $0.acceptsUnlock(payload) }
                    peripheral.respond(to: request, withResult: accepted ? .success : .unlikelyError)
                    events.append(.unlock(payload))
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .config:
                if let payload = try? SitBreakBLEProtocol.decodeConfig(data) {
                    peripheral.respond(to: request, withResult: .success)
                    events.append(.config(payload))
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .start:
                if (try? SitBreakBLEProtocol.decodeStart(data)) != nil {
                    peripheral.respond(to: request, withResult: .success)
                    events.append(.start)
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .end:
                if (try? SitBreakBLEProtocol.decodeEnd(data)) != nil {
                    peripheral.respond(to: request, withResult: .success)
                    events.append(.end)
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .steps:
                if let count = try? SitBreakBLEProtocol.decodeSteps(data) {
                    peripheral.respond(to: request, withResult: .success)
                    events.append(.steps(count))
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .status:
                peripheral.respond(to: request, withResult: .requestNotSupported)
            }
        }
        Task { @MainActor in
            self.dispatch(events)
        }
    }

    nonisolated func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        if request.characteristic.uuid == CBUUID(nsuuid: SitBreakBLEProtocol.statusCharacteristicUUID) {
            request.value = statusBytes.withLock { $0 }
            peripheral.respond(to: request, withResult: .success)
        } else {
            peripheral.respond(to: request, withResult: .requestNotSupported)
        }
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
            permissions: [.writeable]
        )
        let status = CBMutableCharacteristic(
            type: CBUUID(nsuuid: SitBreakBLEProtocol.statusCharacteristicUUID),
            properties: [.read, .notify],
            value: nil,
            permissions: [.readable]
        )
        unlockCharacteristic = unlock
        statusCharacteristic = status

        let service = CBMutableService(
            type: CBUUID(nsuuid: SitBreakBLEProtocol.serviceUUID),
            primary: true
        )
        service.characteristics = [unlock, status]
        manager.add(service)
    }

    /// Service UUID only. A local name plus a 128-bit UUID overflows the 31-byte advert
    /// and iOS then never sees the service it is scanning for.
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

private enum MacBLEWriteEvent: Sendable {
    case unlock(SitBreakBLEProtocol.UnlockPayload)
    case config(SitBreakBLEProtocol.ConfigPayload)
    case start
    case end
    case steps(Int)
}
