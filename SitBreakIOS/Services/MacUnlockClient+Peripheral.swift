@preconcurrency import CoreBluetooth
import Foundation
import SitBreakCore

extension MacUnlockClient: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        SitBreakMainQueue.assumeIsolated {
            guard let services = peripheral.services else { return }
            for service in services where service.uuid == self.serviceUUID {
                peripheral.discoverCharacteristics([self.unlockUUID, self.statusUUID], for: service)
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        SitBreakMainQueue.assumeIsolated {
            guard let characteristics = service.characteristics else { return }
            for characteristic in characteristics {
                if characteristic.uuid == self.unlockUUID {
                    self.unlockCharacteristic = characteristic
                } else if characteristic.uuid == self.statusUUID {
                    self.statusCharacteristic = characteristic
                    if characteristic.properties.contains(.notify) {
                        peripheral.setNotifyValue(true, for: characteristic)
                    }
                    if characteristic.properties.contains(.read) {
                        peripheral.readValue(for: characteristic)
                    }
                }
            }
            if self.unlockCharacteristic != nil || self.statusCharacteristic != nil {
                self.state = .connected
                self.flushPendingWrites()
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        let uuid = characteristic.uuid
        let data = characteristic.value
        SitBreakMainQueue.assumeIsolated {
            guard uuid == self.statusUUID, let data else { return }
            if let payload = try? SitBreakBLEProtocol.decodeStatus(data) {
                self.applyStatus(payload)
            } else if let text = String(data: data, encoding: .utf8), !text.isEmpty {
                self.macStatus = text
            }
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didWriteValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        let uuid = characteristic.uuid
        let failed = error != nil
        SitBreakMainQueue.assumeIsolated {
            guard uuid == self.unlockUUID else { return }
            self.finishWrite(failed: failed)
        }
    }
}
