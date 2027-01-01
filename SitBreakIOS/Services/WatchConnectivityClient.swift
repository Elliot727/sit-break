import Foundation
import SitBreakCore
import WatchConnectivity

/// WatchConnectivity types are not Sendable. Dictionary conversion stays here.
@MainActor
enum WatchConnectivityClient {
    static var isSupported: Bool { WCSession.isSupported() }

    static func activate(delegate: WCSessionDelegate) {
        guard isSupported else { return }
        let session = WCSession.default
        session.delegate = delegate
        session.activate()
    }

    static func send(_ message: CompanionWireMessage) {
        guard isSupported else { return }
        let session = WCSession.default
        let payload = dictionary(from: message)
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil) { _ in
                Task { @MainActor in
                    transfer(message)
                }
            }
        } else {
            session.transferUserInfo(payload)
        }
    }

    static func transfer(_ message: CompanionWireMessage) {
        guard isSupported else { return }
        WCSession.default.transferUserInfo(dictionary(from: message))
    }

    static func updateContext(_ message: CompanionWireMessage) {
        guard isSupported else { return }
        try? WCSession.default.updateApplicationContext(dictionary(from: message))
    }

    static func dictionary(from message: CompanionWireMessage) -> [String: Any] {
        var payload: [String: Any] = [
            "event": message.event,
            "breakID": message.breakID,
            "sentAt": message.sentAt,
        ]
        if let count = message.count {
            payload["count"] = count
        }
        if let dueAt = message.dueAt {
            payload["dueAt"] = dueAt
        }
        if let stepTarget = message.stepTarget {
            payload["stepTarget"] = stepTarget
        }
        return payload
    }

}

enum WatchConnectivityPayload {
    static func parsed(_ raw: [String: Any]) -> (
        event: String?,
        count: Int,
        breakID: Int,
        sentAt: Double
    ) {
        (
            raw["event"] as? String,
            raw["count"] as? Int ?? 0,
            raw["breakID"] as? Int ?? 0,
            raw["sentAt"] as? Double ?? 0
        )
    }
}
