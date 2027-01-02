import Foundation

/// The Mac break id this walk will unlock. Status can move on to a newer lock
/// while a delayed `sendUnlock` still has to name the walk that is attached.
public struct WalkUnlockIdentity: Equatable, Sendable {
    public private(set) var attached = false
    /// Frozen once this walk sees `activeBreak`. Later status ids do not replace it.
    public private(set) var walkBreakID: UInt32 = 0
    public private(set) var latestStatusID: UInt32 = 0

    public init() {}

    public mutating func attach(macPhase: SitBreakPhase) {
        attached = true
        walkBreakID = 0
        if macPhase == .activeBreak, latestStatusID != 0 {
            walkBreakID = latestStatusID
        }
    }

    public mutating func noteStatus(breakID: UInt32, phase: SitBreakPhase) {
        if breakID != 0 {
            latestStatusID = breakID
        }
        guard attached, walkBreakID == 0, breakID != 0, phase == .activeBreak else { return }
        walkBreakID = breakID
    }

    /// Id to stamp on an unlock write. 0 means this walk has not seen its lock yet.
    public var unlockBreakID: UInt32 {
        walkBreakID
    }

    public mutating func detach() {
        attached = false
        walkBreakID = 0
    }

    /// Reloads a frozen lock after a bluetooth-central relaunch so retry writes
    /// still name the walk that queued the UNLOCK.
    public mutating func restoreAttached(breakID: UInt32) {
        attached = true
        guard breakID != 0 else { return }
        latestStatusID = breakID
        walkBreakID = breakID
    }
}
