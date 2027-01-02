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
        identityCharacteristic = nil
        challengeCharacteristic = nil
        pairingCharacteristic = nil
        challengeNonce = nil
        scannedIdentity = nil
        writeCounter = 0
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
            if state == .versionMismatch {
                stopScan()
                return
            }
            guard wantsMacLink else {
                state = .unpaired
                stopScan()
                return
            }
            if peripheral?.state == .connected, unlockCharacteristic != nil || statusCharacteristic != nil, challengeNonce != nil {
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
        guard wantsMacLink else { return }
        if skippedPeripheralIDs.contains(id) { return }
        stopScan()
        guard let found = central?.retrievePeripherals(withIdentifiers: [id]).first else {
            if shouldRetryMacLink {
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
}
