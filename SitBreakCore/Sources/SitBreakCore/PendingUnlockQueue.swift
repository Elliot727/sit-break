import Foundation

/// Semantic UNLOCK that must survive BLE dropouts and the 5s write timeout.
///
/// `SitBreakBLEWriteQueue` holds the bytes. This type decides whether those
/// bytes still belong to the walk we are on: keep across disconnect and timeout,
/// send once when the link is back, drop only on success or a newer Mac lock.
public struct PendingUnlockQueue: Equatable, Sendable, Codable {
    public struct Item: Equatable, Sendable, Codable {
        public var breakID: UInt32
        public var steps: Int
        public var aptResetCompleted: Bool

        public init(breakID: UInt32, steps: Int, aptResetCompleted: Bool) {
            self.breakID = breakID
            self.steps = steps
            self.aptResetCompleted = aptResetCompleted
        }
    }

    public private(set) var item: Item?

    public init(item: Item? = nil) {
        self.item = item
    }

    public var isQueued: Bool { item != nil }

    /// Bytes to park on `SitBreakBLEWriteQueue.pendingUnlock`.
    public var encoded: Data? {
        guard let item else { return nil }
        return SitBreakBLEProtocol.encodeUnlock(
            .unlock(steps: item.steps, aptResetCompleted: item.aptResetCompleted, breakID: item.breakID)
        )
    }

    public mutating func enqueue(steps: Int, aptResetCompleted: Bool, breakID: UInt32) {
        let keptID = breakID != 0 ? breakID : (item?.breakID ?? 0)
        item = Item(
            breakID: keptID,
            steps: max(item?.steps ?? 0, steps),
            aptResetCompleted: aptResetCompleted
        )
    }

    /// A new walk must not send the previous walk's UNLOCK. Same-lock restore keeps it.
    /// Pass `0` when this walk has not seen its Mac lock yet.
    public mutating func prepareForNewBreak(currentBreakID: UInt32) {
        guard let item else { return }
        if currentBreakID == 0 || item.breakID != currentBreakID {
            self.item = nil
        }
    }

    /// Mac moved on to a different active lock. A queued UNLOCK for the old id is stale.
    public mutating func dropIfMacMoved(to breakID: UInt32, phase: SitBreakPhase) {
        guard phase == .activeBreak, breakID != 0, let item, item.breakID != breakID else { return }
        self.item = nil
    }

    public mutating func clearDelivered() {
        item = nil
    }

    public mutating func clear() {
        item = nil
    }
}

/// UserDefaults snapshot so iOS can re-queue after a bluetooth-central relaunch.
public enum PendingUnlockStore {
    public static let defaultsKey = "sitbreak.pendingUnlock.v1"

    public static func load(from defaults: UserDefaults = .standard) -> PendingUnlockQueue {
        guard let data = defaults.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(PendingUnlockQueue.self, from: data) else {
            return PendingUnlockQueue()
        }
        return decoded
    }

    public static func save(_ queue: PendingUnlockQueue, to defaults: UserDefaults = .standard) {
        if queue.item == nil {
            defaults.removeObject(forKey: defaultsKey)
            return
        }
        defaults.set(try? JSONEncoder().encode(queue), forKey: defaultsKey)
    }
}
