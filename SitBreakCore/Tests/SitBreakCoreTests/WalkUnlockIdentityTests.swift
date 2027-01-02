import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct WalkUnlockIdentityTests {
    @Test func droppedLinkKeepsTheUnlockBreakId() {
        var walk = WalkUnlockIdentity()
        walk.attach(macPhase: .sitting)
        walk.noteStatus(breakID: 11, phase: .activeBreak)
        #expect(walk.unlockBreakID == 11)
        walk.noteStatus(breakID: 0, phase: .idle)
        #expect(walk.unlockBreakID == 11)
        #expect(walk.attached)
    }

    @Test func detachClearsTheAttachedLock() {
        var walk = WalkUnlockIdentity()
        walk.noteStatus(breakID: 7, phase: .activeBreak)
        walk.attach(macPhase: .activeBreak)
        #expect(walk.unlockBreakID == 7)
        #expect(walk.attached)
        walk.detach()
        #expect(!walk.attached)
        #expect(walk.unlockBreakID == 0)
        walk.noteStatus(breakID: 8, phase: .activeBreak)
        #expect(walk.unlockBreakID == 0)
    }

    @Test func statusZeroDoesNotReplaceTheLatestId() {
        var walk = WalkUnlockIdentity()
        walk.noteStatus(breakID: 4, phase: .sitting)
        walk.noteStatus(breakID: 0, phase: .activeBreak)
        walk.attach(macPhase: .activeBreak)
        #expect(walk.unlockBreakID == 4)
    }

    @Test func restoreAttachedFreezesTheQueuedBreakId() {
        var walk = WalkUnlockIdentity()
        walk.restoreAttached(breakID: 19)
        #expect(walk.attached)
        #expect(walk.unlockBreakID == 19)
        walk.noteStatus(breakID: 20, phase: .activeBreak)
        #expect(walk.unlockBreakID == 19)
    }
}
