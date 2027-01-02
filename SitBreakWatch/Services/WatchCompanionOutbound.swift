import Foundation
import SitBreakCore

/// WatchConnectivity payloads waiting until the phone session is reachable.
struct WatchCompanionOutbound {
    var ready = false
    private(set) var queued: [CompanionWireMessage] = []

    mutating func enqueue(
        event: String,
        count: Int? = nil,
        breakID: Int,
        walkOwner: WalkOwner? = nil,
        now: Date = Date()
    ) {
        queued.append(
            CompanionWireMessage(
                event: event,
                breakID: breakID,
                sentAt: now.timeIntervalSince1970,
                count: count,
                walkOwner: walkOwner
            )
        )
    }

    mutating func dequeueAll() -> [CompanionWireMessage] {
        let batch = queued
        queued.removeAll()
        return batch
    }
}
