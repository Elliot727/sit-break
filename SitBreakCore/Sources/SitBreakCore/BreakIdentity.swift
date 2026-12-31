import Foundation

/// Monotonic break ids that keep moving forward after a relaunch.
///
/// A 1-based counter stored only in memory restarts at 1, so the other
/// companion can treat a real start as an already-closed replay.
public enum BreakIdentity {
    /// Next id, never lower than `previous` or the current unix second.
    public static func next(previous: Int, now: Date = Date()) -> Int {
        let stamp = max(0, Int(now.timeIntervalSince1970))
        return max(previous, stamp) + 1
    }

    public static func next(previous: UInt32, now: Date = Date()) -> UInt32 {
        let next = Self.next(previous: Int(previous), now: now)
        return UInt32(clamping: next)
    }

    /// Two-byte id for ATT notifies and writes. Default MTU leaves 20 bytes of value.
    public static func nextWire(previous: UInt32) -> UInt32 {
        var next = UInt32(UInt16(truncatingIfNeeded: previous) &+ 1)
        if next == 0 { next = 1 }
        return next
    }
}
