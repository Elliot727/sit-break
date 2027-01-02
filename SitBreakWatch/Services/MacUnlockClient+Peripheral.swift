import CoreBluetooth
import Foundation
import SitBreakCore

extension MacUnlockClient: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        Task { @MainActor in
            self.handleDiscoveredServices()
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        Task { @MainActor in
            self.handleDiscoveredCharacteristics()
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        let uuid = characteristic.uuid.uuidString
        let data = characteristic.value
        let readError = error
        Task { @MainActor in
            if let readError {
                self.handleProtectedReadFailed(uuid, error: readError)
                return
            }
            guard let data else { return }
            switch uuid {
            case SitBreakBLEProtocol.statusCharacteristicUUIDString:
                if let payload = try? SitBreakBLEProtocol.decodeStatus(data) {
                    self.applyStatus(payload)
                } else if let text = String(data: data, encoding: .utf8), !text.isEmpty {
                    self.macStatus = text
                }
            case SitBreakBLEProtocol.identityCharacteristicUUIDString:
                self.handleIdentityData(data)
            case SitBreakBLEProtocol.challengeCharacteristicUUIDString:
                self.handleChallengeData(data)
            case SitBreakBLEProtocol.pairingCharacteristicUUIDString:
                self.handlePairingResult(data)
            default:
                break
            }
        }
    }

    nonisolated func peripheral(
        _ peripheral: CBPeripheral,
        didWriteValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        let uuid = characteristic.uuid.uuidString
        let failed = error != nil
        Task { @MainActor in
            if uuid == SitBreakBLEProtocol.pairingCharacteristicUUIDString {
                self.finishPairingWrite(failed: failed)
                return
            }
            guard uuid == SitBreakBLEProtocol.unlockCharacteristicUUIDString else { return }
            self.finishWrite(failed: failed)
        }
    }
}
