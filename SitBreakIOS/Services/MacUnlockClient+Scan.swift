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
        identityCharacteristic = nil
        challengeCharacteristic = nil
        pairingCharacteristic = nil
        resetLinkSecrets()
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
            if state == .versionMismatch {
                stopScan()
                return
            }
            guard wantsMacLink else {
                state = .unpaired
                stopScan()
                return
            }
            if peripheral?.state == .connected, statusCharacteristic != nil || unlockCharacteristic != nil, challengeNonce != nil {
                state = .connected
                flushPendingWrites()
                return
            }
            let known = central.retrieveConnectedPeripherals(withServices: [serviceUUID])
                .first { !skippedPeripheralIDs.contains($0.identifier) }
            if let first = known {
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
        if state != .unlocked, state != .versionMismatch {
            state = wantsMacLink ? .outOfRange : .unpaired
        }
        if shouldRetryMacLink {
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
        guard wantsMacLink else {
            state = .unpaired
            return
        }
        guard let first = central?.retrievePeripherals(withIdentifiers: ids).first else {
            if shouldRetryMacLink {
                startCentralAndScan(timeout: 10)
            }
            return
        }
        // Identity is checked after GATT discovery. Wrong Mac IDs are skipped;
        // a queued unlock is only sealed once that identity is adopted.
        adopt(first)
        if first.state != .connected {
            central?.connect(first, options: nil)
        }
    }

    func handleDiscovered(_ id: UUID) {
        guard wantsMacLink else { return }
        if skippedPeripheralIDs.contains(id) { return }
        stopScan()
        guard let found = central?.retrievePeripherals(withIdentifiers: [id]).first else {
            if shouldRetryMacLink {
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
            peripheral.discoverCharacteristics(
                [unlockUUID, statusUUID, identityUUID, challengeUUID, pairingUUID],
                for: service
            )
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
            } else if characteristic.uuid == identityUUID {
                identityCharacteristic = characteristic
            } else if characteristic.uuid == challengeUUID {
                challengeCharacteristic = characteristic
            } else if characteristic.uuid == pairingUUID {
                pairingCharacteristic = characteristic
            }
        }
        if let identityCharacteristic {
            peripheral.readValue(for: identityCharacteristic)
        } else {
            state = .versionMismatch
            rejectCurrentPeripheral(keepSkipping: true)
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
