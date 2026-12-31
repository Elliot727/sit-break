@preconcurrency import CoreBluetooth
import Foundation
import SitBreakCore

extension MacUnlockClient: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        SitBreakMainQueue.assumeIsolated {
            self.scanIfPoweredOn()
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        // The central is created on the main queue, so this array is already there.
        nonisolated(unsafe) let restored = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral] ?? []
        SitBreakMainQueue.assumeIsolated {
            self.keepAliveEnabled = true
            self.central = central
            central.delegate = self
            self.applyRestoredPeripherals(restored)
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        SitBreakMainQueue.assumeIsolated {
            self.stopScan()
            self.peripheral = peripheral
            peripheral.delegate = self
            self.state = .connecting
            central.connect(peripheral, options: nil)
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        SitBreakMainQueue.assumeIsolated {
            peripheral.discoverServices([self.serviceUUID])
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        SitBreakMainQueue.assumeIsolated {
            self.state = .outOfRange
            if self.keepAliveEnabled {
                self.startCentralAndScan(timeout: 15)
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        SitBreakMainQueue.assumeIsolated {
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
