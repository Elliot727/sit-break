import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct WalkUnlockIdentityTests {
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
}
