import CoreBluetooth
import Foundation
import SitBreakCore

extension MacUnlockClient {
    func tearDownRadio() {
        scanTask?.cancel()
        scanTask = nil
        writeTimeout.cancel()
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

    func sleepAfterPeek() {
        guard !keepAliveEnabled else { return }
        tearDownRadio()
        state = .idle
    }

    func applyRestoredIdentifiers(_ ids: [UUID]) {
        guard let first = central?.retrievePeripherals(withIdentifiers: ids).first else {
            if keepAliveEnabled || writes.hasPending {
                startCentralAndScan(timeout: 10)
            }
            return
        }
        adopt(first)
        if first.state != .connected {
            central?.connect(first, options: nil)
        }
    }

    func handleDiscovered(_ id: UUID) {
        stopScan()
        guard let found = central?.retrievePeripherals(withIdentifiers: [id]).first else {
            if keepAliveEnabled || writes.hasPending {
                startCentralAndScan(timeout: 10)
            }
            return
        }
        adopt(found)
        if found.state != .connected {
            central?.connect(found, options: nil)
        }
    }

    func handleDiscoveredServices() {
        guard let peripheral, let services = peripheral.services else { return }
        for service in services where service.uuid == serviceUUID {
            peripheral.discoverCharacteristics([unlockUUID, statusUUID], for: service)
        }
    }

    func handleDiscoveredCharacteristics() {
        guard let peripheral else { return }
        let characteristics = peripheral.services?.flatMap { $0.characteristics ?? [] } ?? []
        for characteristic in characteristics {
            if characteristic.uuid == unlockUUID {
                unlockCharacteristic = characteristic
            } else if characteristic.uuid == statusUUID {
                statusCharacteristic = characteristic
                if characteristic.properties.contains(.notify) {
                    peripheral.setNotifyValue(true, for: characteristic)
                }
                if characteristic.properties.contains(.read) {
                    peripheral.readValue(for: characteristic)
                }
            }
        }
        if unlockCharacteristic != nil || statusCharacteristic != nil {
            state = .connected
            flushPendingWrites()
        }
    }

    private func adopt(_ found: CBPeripheral) {
        peripheral = found
        found.delegate = self
        state = .connecting
        if found.state == .connected {
            found.discoverServices([serviceUUID])
        }
    }
}
