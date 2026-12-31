@preconcurrency import CoreBluetooth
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
        pendingUnlock = nil
        startCentralAndScan(timeout: 8)
    }

    func prepareForBreak() {
        peekOnly = false
        keepAliveEnabled = true
        didWriteUnlock = false
        pendingUnlock = nil
        walkUnlock.attach(macPhase: remotePhase)
        startCentralAndScan(timeout: 20)
    }

    func sleep() {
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
            central = CBCentralManager(delegate: self, queue: .main, options: nil)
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
}
