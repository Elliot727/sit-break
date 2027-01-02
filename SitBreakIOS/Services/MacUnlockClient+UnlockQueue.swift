import Foundation
import SitBreakCore

extension MacUnlockClient {
    func rehydrateQueuedUnlock() {
        pendingUnlocks = PendingUnlockStore.load()
        applyQueuedUnlockToWrites()
        if let item = pendingUnlocks.item {
            walkUnlock.restoreAttached(breakID: item.breakID)
            peekOnly = false
            keepAliveEnabled = true
        }
    }

    func queueUnlock(steps: Int, aptResetCompleted: Bool) {
        pendingUnlocks.enqueue(
            steps: steps,
            aptResetCompleted: aptResetCompleted,
            breakID: walkUnlock.unlockBreakID
        )
        applyQueuedUnlockToWrites()
        persistQueuedUnlock()
    }

    func clearQueuedUnlock() {
        pendingUnlocks.clear()
        applyQueuedUnlockToWrites()
        persistQueuedUnlock()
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
