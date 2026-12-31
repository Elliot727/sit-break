import Foundation

/// WatchConnectivity payloads waiting until the phone session is reachable.
struct WatchCompanionOutbound {
    var ready = false
    private(set) var queued: [[String: Any]] = []

    mutating func enqueue(event: String, count: Int? = nil, breakID: Int, now: Date = Date()) {
        var payload: [String: Any] = [
            "event": event,
            "breakID": breakID,
            "sentAt": now.timeIntervalSince1970
        ]
        if let count {
            payload["count"] = count
        }
        queued.append(payload)
    }

    mutating func dequeueAll() -> [[String: Any]] {
        let batch = queued
        queued.removeAll()
        return batch
    }
}
