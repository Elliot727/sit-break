import CoreBluetooth
import Foundation
import SitBreakCore

extension MacUnlockClient {
    func sendUnlock(steps: Int, aptResetCompleted: Bool) {
        pendingUnlocks.enqueue(
            steps: steps,
            aptResetCompleted: aptResetCompleted,
            breakID: walkUnlock.unlockBreakID,
            macID: credential?.macID
        )
        pendingUnlock = pendingUnlocks.encoded
        peekOnly = false
        keepAliveEnabled = true
        flushPendingWrites()
    }

    func sendConfig(
        stepTarget: Int,
        aptResetEnabled: Bool,
        sitDurationMinutes: Int?,
        holdForMicrophone: Bool?,
        showLiveActivity: Bool?
    ) {
        pendingConfig.set(steps: stepTarget, apt: aptResetEnabled)
        pendingConfigPayload = SitBreakBLEProtocol.encodeConfig(
            .init(
                stepTarget: stepTarget,
                aptResetEnabled: aptResetEnabled,
                sitDurationMinutes: sitDurationMinutes,
                holdForMicrophone: holdForMicrophone,
                showLiveActivity: showLiveActivity
            )
        )
        flushPendingWrites()
    }

    func sendStartBreak() {
        writes.pendingEnd = nil
        writes.pendingStart = SitBreakBLEProtocol.encodeStart(.init())
        writes.startAttempts = 0
        flushPendingWrites()
    }

    func sendEndBreak() {
        writes.pendingStart = nil
        writes.pendingSteps = nil
        writes.pendingEnd = SitBreakBLEProtocol.encodeEnd()
        writes.startAttempts = 0
        flushPendingWrites()
    }

    func sendSteps(_ count: Int) {
        writes.pendingSteps = SitBreakBLEProtocol.encodeSteps(count)
        flushPendingWrites()
    }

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
        startWriteTimeout()
    }

    func finishWrite(failed: Bool) {
        cancelWriteTimeout()
        switch writes.finish(failed: failed) {
        case .idle:
            return
        case .unlockFailed:
            state = .writeFailed
        case .unlockSucceeded:
            didWriteUnlock = true
            if writes.pendingUnlock == nil {
                pendingUnlocks.clearDelivered()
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
        cancelWriteTimeout()
        writes.noteLinkReset()
    }

    func startWriteTimeout() {
        writeTimeoutTask?.cancel()
        writeTimeoutTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(SitBreakBLEWriteQueue.writeResponseTimeout))
            guard let self, !Task.isCancelled else { return }
            self.handleWriteTimeout()
        }
    }

    func cancelWriteTimeout() {
        writeTimeoutTask?.cancel()
        writeTimeoutTask = nil
    }

    func handleWriteTimeout() {
        writeTimeoutTask = nil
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
