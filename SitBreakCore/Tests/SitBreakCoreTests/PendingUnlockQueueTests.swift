import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct PendingUnlockQueueTests {
    @Test func outOfRangeThenBackSendsOneUnlock() {
        var pending = PendingUnlockQueue()
        var writes = SitBreakBLEWriteQueue()
        pending.enqueue(steps: 150, aptResetCompleted: true, breakID: 9)
        writes.pendingUnlock = pending.encoded
        #expect(writes.beginNext()?.command == .unlock)
        writes.abandonInFlight()
        writes.noteLinkReset()
        #expect(pending.isQueued)
        #expect(writes.pendingUnlock == pending.encoded)
        let retry = writes.beginNext()
        #expect(retry?.command == .unlock)
        #expect(retry?.payload == pending.encoded)
        #expect(writes.finish(failed: false) == .unlockSucceeded)
        pending.clearDelivered()
        writes.pendingUnlock = pending.encoded
        #expect(writes.beginNext() == nil)
    }

    @Test func newBreakClearsAStaleUnlock() {
        var pending = PendingUnlockQueue()
        pending.enqueue(steps: 150, aptResetCompleted: false, breakID: 4)
        pending.prepareForNewBreak(currentBreakID: 5)
        #expect(!pending.isQueued)

        pending.enqueue(steps: 160, aptResetCompleted: true, breakID: 5)
        pending.prepareForNewBreak(currentBreakID: 5)
        #expect(pending.item?.breakID == 5)
        #expect(pending.item?.steps == 160)

        pending.prepareForNewBreak(currentBreakID: 0)
        #expect(!pending.isQueued)
    }

    @Test func timeoutDoesNotDropTheUnlock() {
        var pending = PendingUnlockQueue()
        var writes = SitBreakBLEWriteQueue()
        let payload = SitBreakBLEProtocol.encodeUnlock(
            .unlock(steps: 150, aptResetCompleted: false, breakID: 11)
        )
        pending.enqueue(steps: 150, aptResetCompleted: false, breakID: 11)
        writes.pendingUnlock = pending.encoded
        #expect(writes.beginNext() != nil)
        writes.abandonInFlight()
        #expect(SitBreakBLEWriteQueue.writeResponseTimeout == 5)
        #expect(pending.encoded == payload)
        #expect(writes.pendingUnlock == payload)
        #expect(writes.beginNext() == nil)
        writes.noteLinkReset()
        #expect(writes.beginNext()?.payload == payload)
        #expect(writes.finish(failed: true) == .unlockFailed)
        #expect(writes.pendingUnlock == payload)
        #expect(pending.isQueued)
    }

    @Test func laterMacLockDropsAStaleUnlock() {
        var pending = PendingUnlockQueue()
        pending.enqueue(steps: 150, aptResetCompleted: false, breakID: 2)
        pending.dropIfMacMoved(to: 2, phase: .activeBreak)
        #expect(pending.isQueued)
        pending.dropIfMacMoved(to: 0, phase: .idle)
        #expect(pending.isQueued)
        pending.dropIfMacMoved(to: 3, phase: .activeBreak)
        #expect(!pending.isQueued)
    }

    @Test func unstampedUnlockIsNotSentAndIsNotDroppedAsStale() {
        var pending = PendingUnlockQueue()
        pending.enqueue(steps: 150, aptResetCompleted: true, breakID: 0)
        #expect(pending.isQueued)
        #expect(pending.encoded == nil)
        pending.dropIfMacMoved(to: 7, phase: .activeBreak)
        #expect(pending.isQueued)
        pending.bindBreakID(7)
        #expect(pending.item?.breakID == 7)
        #expect(pending.encoded == SitBreakBLEProtocol.encodeUnlock(
            .unlock(steps: 150, aptResetCompleted: true, breakID: 7)
        ))
        pending.bindBreakID(8)
        #expect(pending.item?.breakID == 7)
    }

    @Test func restoreSnapshotRequeuesTheSameUnlock() {
        let suite = "sitbreak.tests.pendingUnlock.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        var pending = PendingUnlockQueue()
        pending.enqueue(steps: 180, aptResetCompleted: true, breakID: 14)
        PendingUnlockStore.save(pending, to: defaults)
        var writes = SitBreakBLEWriteQueue()
        let restored = PendingUnlockStore.load(from: defaults)
        writes.pendingUnlock = restored.encoded
        #expect(restored.item?.breakID == 14)
        #expect(restored.item?.steps == 180)
        #expect(writes.beginNext()?.payload == pending.encoded)
        PendingUnlockStore.save(PendingUnlockQueue(), to: defaults)
        #expect(!PendingUnlockStore.load(from: defaults).isQueued)
        defaults.removePersistentDomain(forName: suite)
    }

    @Test func enqueueKeepsTheFrozenBreakIdAndLatestSteps() {
        var pending = PendingUnlockQueue()
        pending.enqueue(steps: 150, aptResetCompleted: false, breakID: 8)
        pending.enqueue(steps: 170, aptResetCompleted: true, breakID: 0)
        #expect(pending.item?.breakID == 8)
        #expect(pending.item?.steps == 170)
        #expect(pending.item?.aptResetCompleted == true)
    }

    @Test func queuedUnlockIsBoundToThePairedMac() {
        let ours = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!
        let other = UUID(uuidString: "BBBBBBBB-CCCC-DDDD-EEEE-FFFFFFFFFFFF")!
        let credential = PairedMacCredential(macID: ours, secret: Data(repeating: 1, count: 16), secretEpoch: 1)
        var pending = PendingUnlockQueue()
        pending.enqueue(steps: 150, aptResetCompleted: true, breakID: 3, macID: ours)
        pending.adopt(for: credential)
        #expect(pending.item?.macID == ours)
        pending.adopt(for: PairedMacCredential(macID: other, secret: Data(repeating: 2, count: 16), secretEpoch: 1))
        #expect(!pending.isQueued)

        pending.enqueue(steps: 160, aptResetCompleted: false, breakID: 4)
        pending.adopt(for: credential)
        #expect(pending.item?.macID == ours)
        pending.adopt(for: nil)
        #expect(!pending.isQueued)
    }
}
