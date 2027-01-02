import Foundation
import SitBreakCore

extension MacUnlockClient {
    var shouldRetryMacLink: Bool {
        keepAliveEnabled || writes.hasPending || pendingUnlocks.isQueued
    }

    func rehydrateQueuedUnlock() {
        pendingUnlocks = PendingUnlockStore.load()
        pendingUnlocks.adopt(for: PairingCredentialStore.load())
        persistQueuedUnlock()
        applyQueuedUnlockToWrites()
        if let item = pendingUnlocks.item {
            walkUnlock.restoreAttached(breakID: item.breakID)
            peekOnly = false
            keepAliveEnabled = true
        }
    }

    /// `willRestoreState` only runs after a `CBCentralManager` is created with
    /// `sitbreak.ios.central`. Process death must rebuild that central here.
    func resumeRadioIfUnlockQueued() {
        guard pendingUnlocks.isQueued, credential != nil else { return }
        startCentralAndScan(timeout: 10)
    }

    func queueUnlock(steps: Int, aptResetCompleted: Bool) {
        pendingUnlocks.enqueue(
            steps: steps,
            aptResetCompleted: aptResetCompleted,
            breakID: walkUnlock.unlockBreakID,
            macID: credential?.macID ?? PairingCredentialStore.load()?.macID
        )
        applyQueuedUnlockToWrites()
        persistQueuedUnlock()
    }

    func clearQueuedUnlock() {
        pendingUnlocks.clear()
        applyQueuedUnlockToWrites()
        persistQueuedUnlock()
    }

    func reconcileQueuedUnlock() {
        let queued = pendingUnlocks
        pendingUnlocks.dropIfMacMoved(to: walkUnlock.latestStatusID, phase: remotePhase)
        pendingUnlocks.bindBreakID(walkUnlock.unlockBreakID)
        guard pendingUnlocks != queued else { return }
        applyQueuedUnlockToWrites()
        persistQueuedUnlock()
        flushPendingWrites()
    }

    func applyQueuedUnlockToWrites() {
        writes.pendingUnlock = pendingUnlocks.encoded
    }

    func persistQueuedUnlock() {
        PendingUnlockStore.save(pendingUnlocks)
    }

    var currentMacBreakID: UInt32 {
        remotePhase == .activeBreak ? walkUnlock.latestStatusID : 0
    }
}
