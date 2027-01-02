import CoreBluetooth
import Foundation
import SitBreakCore

extension MacUnlockClient: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in
            self.scanIfPoweredOn()
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        let ids = ((dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral]) ?? [])
            .map(\.identifier)
        Task { @MainActor in
            self.keepAliveEnabled = true
            self.central?.delegate = self
            if self.writes.pendingUnlock == nil, let encoded = self.pendingUnlocks.encoded {
                self.writes.pendingUnlock = encoded
            }
            self.applyRestoredIdentifiers(ids)
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let id = peripheral.identifier
        Task { @MainActor in
            self.handleDiscovered(id)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            self.peripheral?.discoverServices([self.serviceUUID])
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor in
            self.state = .outOfRange
            if self.keepAliveEnabled || self.writes.hasPending {
                self.startCentralAndScan(timeout: 15)
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor in
            self.noteDisconnectedWrite()
            if self.didWriteUnlock {
                self.unlockCharacteristic = nil
                self.statusCharacteristic = nil
                self.peripheral = nil
                if self.keepAliveEnabled || self.writes.hasPending {
                    self.state = .scanning
                    self.startCentralAndScan(timeout: 10)
                }
                return
            }
            self.unlockCharacteristic = nil
            self.statusCharacteristic = nil
            self.clearRemoteStatus()
            if self.peekOnly, !self.keepAliveEnabled {
                self.sleep()
                return
            }
            if self.state != .unlocked {
                self.state = .outOfRange
            }
            if self.keepAliveEnabled || self.writes.hasPending {
                self.startCentralAndScan(timeout: 10)
            }
        }
    }
}
