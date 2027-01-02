import Foundation
import SitBreakCore

/// Outbound WatchConnectivity queue and application-context slot.
@MainActor
struct WatchConnectivityMailbox {
    var ready = false
    private var queued: [CompanionWireMessage] = []
    private var latestContext: CompanionWireMessage?

    /// Latest sit state for the watch. Application context replaces the queue, so a
    /// sleeping watch still gets the current due time instead of a delayed user-info transfer.
    mutating func storeContext(
        event: String,
        dueAt: TimeInterval?,
        stepTarget: Int,
        breakID: Int,
        walkOwner: WalkOwner? = nil
    ) {
        latestContext = CompanionWireMessage(
            event: event,
            breakID: breakID,
            dueAt: dueAt,
            stepTarget: stepTarget,
            walkOwner: walkOwner
        )
        pushStoredContext()
    }

    func pushStoredContext() {
        guard ready, let latestContext else { return }
        WatchConnectivityClient.updateContext(latestContext)
    }

    mutating func send(event: String, count: Int? = nil, breakID: Int, walkOwner: WalkOwner? = nil) {
        queued.append(CompanionWireMessage(event: event, breakID: breakID, count: count, walkOwner: walkOwner))
        flushQueued()
    }

    mutating func flushQueued() {
        guard ready else { return }
        let batch = queued
        queued.removeAll()
        for payload in batch {
            WatchConnectivityClient.send(payload)
        }
    }

    func isFresh(_ sentAt: Double, now: Date = Date()) -> Bool {
        WatchConnectivityFreshness.isFresh(sentAt: sentAt, now: now)
    }
}
