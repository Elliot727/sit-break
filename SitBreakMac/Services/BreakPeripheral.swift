@preconcurrency import CoreBluetooth
import Foundation
import os.log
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

    @MainActor
    override init() {
        super.init()
        manager = CBPeripheralManager(delegate: self, queue: .main)
    }

    func sync(status: SitBreakBLEProtocol.StatusPayload) {
        let encoded = SitBreakBLEProtocol.encodeStatus(status)
        if encoded != lastStatus {
            lastStatus = encoded
            pushStatus()
        }
        startAdvertisingIfReady()
    }

    nonisolated func peripheralManagerDidUpdateState(_ peripheral: CBPeripheralManager) {
        SitBreakMainQueue.assumeIsolated {
            self.handleManagerState(peripheral)
        }
    }

    nonisolated func peripheralManager(_ peripheral: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        SitBreakMainQueue.assumeIsolated {
            if let error {
                self.log.error("Add service failed: \(error.localizedDescription, privacy: .public)")
                self.serviceReady = false
                return
            }
            self.serviceReady = true
            self.log.info("SitBreak service ready")
            self.startAdvertisingIfReady()
            self.pushStatus()
        }
    }

    nonisolated func peripheralManager(
        _ peripheral: CBPeripheralManager,
        central: CBCentral,
        didSubscribeTo characteristic: CBCharacteristic
    ) {
        SitBreakMainQueue.assumeIsolated {
            self.notePhoneLink(central.identifier, subscribed: true)
            self.pushStatus()
        }
    }

    nonisolated func peripheralManager(
        _ peripheral: CBPeripheralManager,
        central: CBCentral,
        didUnsubscribeFrom characteristic: CBCharacteristic
    ) {
        SitBreakMainQueue.assumeIsolated {
            self.notePhoneLink(central.identifier, subscribed: false)
        }
    }

    nonisolated func peripheralManagerIsReady(toUpdateSubscribers peripheral: CBPeripheralManager) {
        SitBreakMainQueue.assumeIsolated {
            if self.statusNeedsPush {
                self.pushStatus()
            }
        }
    }

    nonisolated func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        // The peripheral manager is created on the main queue, so these requests are already there.
        nonisolated(unsafe) let writes = requests
        SitBreakMainQueue.assumeIsolated {
            self.handleWrites(peripheral, writes)
        }
    }

    nonisolated func peripheralManager(_ peripheral: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        SitBreakMainQueue.assumeIsolated {
            self.handleRead(peripheral, request)
        }
    }

    private func notePhoneLink(_ central: UUID, subscribed: Bool) {
        if subscribed {
            linkedCentrals.insert(central)
        } else {
            linkedCentrals.remove(central)
        }
        onPhoneLink?(!linkedCentrals.isEmpty)
    }

    private func handleManagerState(_ peripheral: CBPeripheralManager) {
        log.info("Bluetooth state \(peripheral.state.rawValue)")
        if peripheral.state == .poweredOn {
            onRadioChange?(nil)
            rebuildService()
        } else {
            serviceReady = false
            linkedCentrals.removeAll()
            onPhoneLink?(false)
            if peripheral.isAdvertising {
                peripheral.stopAdvertising()
            }
            switch peripheral.state {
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

    private func handleWrites(_ peripheral: CBPeripheralManager, _ requests: [CBATTRequest]) {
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
                if let payload = try? SitBreakBLEProtocol.decodeUnlock(data), onUnlock?(payload) == true {
                    peripheral.respond(to: request, withResult: .success)
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .config:
                if let payload = try? SitBreakBLEProtocol.decodeConfig(data) {
                    onConfig?(payload)
                    peripheral.respond(to: request, withResult: .success)
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .start:
                if (try? SitBreakBLEProtocol.decodeStart(data)) != nil {
                    onStart?()
                    peripheral.respond(to: request, withResult: .success)
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .end:
                if (try? SitBreakBLEProtocol.decodeEnd(data)) != nil {
                    onEnd?()
                    peripheral.respond(to: request, withResult: .success)
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .steps:
                if let count = try? SitBreakBLEProtocol.decodeSteps(data) {
                    onSteps?(count)
                    peripheral.respond(to: request, withResult: .success)
                } else {
                    peripheral.respond(to: request, withResult: .unlikelyError)
                }
            case .status:
                peripheral.respond(to: request, withResult: .requestNotSupported)
            }
        }
    }

    private func handleRead(_ peripheral: CBPeripheralManager, _ request: CBATTRequest) {
        if request.characteristic.uuid == CBUUID(nsuuid: SitBreakBLEProtocol.statusCharacteristicUUID) {
            request.value = lastStatus
            peripheral.respond(to: request, withResult: .success)
        } else {
            peripheral.respond(to: request, withResult: .requestNotSupported)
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
