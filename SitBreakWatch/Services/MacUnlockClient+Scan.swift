import CoreBluetooth
import Foundation
import SitBreakCore

extension MacUnlockClient {
    func keepAlive() {
        peekOnly = false
        keepAliveEnabled = true
        startCentralAndScan(timeout: 30)
    }

    func peekStatusWhileOpen() {
        if keepAliveEnabled {
            keepAlive()
            return
        }
        peekOnly = true
        didWriteUnlock = false
        pendingUnlocks.clear()
        pendingUnlock = nil
        startCentralAndScan(timeout: 8)
    }

    func prepareForBreak() {
        peekOnly = false
        keepAliveEnabled = true
        didWriteUnlock = false
        pendingUnlocks.prepareForNewBreak(
            currentBreakID: remotePhase == .activeBreak ? walkUnlock.latestStatusID : 0
        )
        pendingUnlock = pendingUnlocks.encoded
        walkUnlock.attach(macPhase: remotePhase)
        startCentralAndScan(timeout: 20)
    }

    func sleep() {
        pendingUnlocks.clear()
        writes.clearAll()
        cancelWriteTimeout()
        peekOnly = false
        keepAliveEnabled = false
        walkUnlock.detach()
        scanTask?.cancel()
        scanTask = nil
        stopScan()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
        peripheral = nil
        unlockCharacteristic = nil
        statusCharacteristic = nil
        central?.delegate = nil
        central = nil
        clearRemoteStatus()
        state = .idle
    }

    func startCentralAndScan(timeout: TimeInterval) {
        scanTask?.cancel()
        if central == nil {
            central = CBCentralManager(
                delegate: self,
                queue: .main,
                options: [
                    CBCentralManagerOptionRestoreIdentifierKey: Self.restoreIdentifier,
                    CBCentralManagerOptionShowPowerAlertKey: false,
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
            if peripheral?.state == .connected, unlockCharacteristic != nil || statusCharacteristic != nil {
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
            central.scanForPeripherals(withServices: [serviceUUID], options: nil)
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

    func applyRestoredIdentifiers(_ ids: [UUID]) {
        guard let first = central?.retrievePeripherals(withIdentifiers: ids).first else {
            if keepAliveEnabled || writes.hasPending {
                startCentralAndScan(timeout: 10)
            }
            return
        }
        peripheral = first
        first.delegate = self
        state = .connecting
        if first.state == .connected {
            first.discoverServices([serviceUUID])
        } else {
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
        peripheral = found
        found.delegate = self
        state = .connecting
        if found.state == .connected {
            found.discoverServices([serviceUUID])
        } else {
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
}
