import CoreBluetooth
import Foundation
import SitBreakCore

extension MacUnlockClient {
    func writePendingUnlock() {
        flushPendingWrites()
    }

    func flushPendingWrites() {
        guard !writes.isWriting else { return }
        guard let peripheral, peripheral.state == .connected, let unlockCharacteristic else {
            if shouldRetryMacLink {
                startCentralAndScan(timeout: 20)
            }
            return
        }
        guard credential != nil else { return }
        guard challengeNonce != nil else {
            if let challengeCharacteristic {
                peripheral.readValue(for: challengeCharacteristic)
            }
            return
        }
        guard let next = writes.beginNext() else { return }
        guard let sealed = sealedCommand(next.payload) else {
            writes.abandonInFlight()
            return
        }
        peripheral.writeValue(sealed, for: unlockCharacteristic, type: .withResponse)
        writeTimeout.start { [weak self] in
            self?.handleWriteTimeout()
        }
    }

    func finishWrite(failed: Bool) {
        writeTimeout.cancel()
        switch writes.finish(failed: failed) {
        case .idle:
            return
        case .unlockFailed:
            state = .writeFailed
            // Stay put while GATT is still up so a failed write cannot tight-loop.
            // Disconnect / timeout already rescan once the link is gone.
            if peripheral?.state != .connected, shouldRetryMacLink {
                startCentralAndScan(timeout: 10)
            }
        case .unlockSucceeded:
            didWriteUnlock = true
            if writes.pendingUnlock == nil {
                pendingUnlocks.clearDelivered()
                persistQueuedUnlock()
            }
            state = .unlocked
            onUnlocked?()
            flushPendingWrites()
        case .succeeded:
            if state != .unlocked {
                state = .connected
            }
            flushPendingWrites()
        case .retry:
            flushPendingWrites()
        }
    }

    func noteDisconnectedWrite() {
        writeTimeout.cancel()
        writes.noteLinkReset()
    }

    func handleWriteTimeout() {
        guard writes.isWriting else { return }
        // Drop the characteristic first so flush cannot start another withResponse
        // write while cancelPeripheralConnection is still in flight.
        unlockCharacteristic = nil
        writes.abandonInFlight()
        if let peripheral {
            central?.cancelPeripheralConnection(peripheral)
        }
    }
}
