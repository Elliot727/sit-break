import Foundation
@preconcurrency import WatchConnectivity

/// Outbound WatchConnectivity queue and application-context slot.
@MainActor
struct WatchConnectivityMailbox {
    var ready = false
    private var queued: [[String: Any]] = []
    private var latestContext: [String: Any]?

    /// Latest sit state for the watch. Application context replaces the queue, so a
    /// sleeping watch still gets the current due time instead of a delayed user-info transfer.
    mutating func storeContext(event: String, dueAt: TimeInterval?, stepTarget: Int, breakID: Int) {
        var context: [String: Any] = [
            "event": event,
            "breakID": breakID,
            "stepTarget": stepTarget,
            "sentAt": Date().timeIntervalSince1970
        ]
        if let dueAt {
            context["dueAt"] = dueAt
        }
        latestContext = context
        pushStoredContext()
    }

    func pushStoredContext() {
        guard ready, WCSession.isSupported(), let latestContext else { return }
        try? WCSession.default.updateApplicationContext(latestContext)
    }

    mutating func send(event: String, count: Int? = nil, breakID: Int) {
        var payload: [String: Any] = [
            "event": event,
            "breakID": breakID,
            "sentAt": Date().timeIntervalSince1970
        ]
        if let count {
            payload["count"] = count
        }
        guard WCSession.isSupported() else { return }
        queued.append(payload)
        flushQueued()
    }

    mutating func flushQueued() {
        guard ready else { return }
        let wc = WCSession.default
        let batch = queued
        queued.removeAll()
        for payload in batch {
            if wc.isReachable {
                wc.sendMessage(payload, replyHandler: nil) { _ in
                    WCSession.default.transferUserInfo(payload)
                }
            } else {
                wc.transferUserInfo(payload)
            }
        }
    }

    func isFresh(_ sentAt: Double) -> Bool {
        guard sentAt > 0 else { return false }
        return Date().timeIntervalSince1970 - sentAt <= 20 * 60
    }
}
