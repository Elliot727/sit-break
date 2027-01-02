import Foundation
import SitBreakCore
import WatchConnectivity

/// WatchConnectivity types are not Sendable. Dictionary conversion stays here.
@MainActor
enum WatchConnectivityClient {
    private static var stepPings = StepPingCoalescer()
    private static var stepFlush: Task<Void, Never>?

    static var isSupported: Bool { WCSession.isSupported() }

    static var isActivated: Bool {
        isSupported && WCSession.default.activationState == .activated
    }

    static func activate(delegate: WCSessionDelegate) {
        guard isSupported else { return }
        let session = WCSession.default
        session.delegate = delegate
        session.activate()
    }

    static func send(_ message: CompanionWireMessage) {
        guard isActivated else { return }
        if message.event == "steps" {
            enqueueSteps(message)
            return
        }
        if message.event == "startBreak" || message.event == "endBreak" || message.event == "cancelBreak" {
            stepPings.reset()
            stepFlush?.cancel()
            stepFlush = nil
        }
        emit(message)
    }

    static func transfer(_ message: CompanionWireMessage) {
        guard isActivated else { return }
        WCSession.default.transferUserInfo(dictionary(from: message))
    }

    static func updateContext(_ message: CompanionWireMessage) {
        guard isActivated else { return }
        try? WCSession.default.updateApplicationContext(dictionary(from: message))
    }

    /// WatchConnectivity only talks to this iPhone's paired Watch, and only
    /// after activation. Skip the long-term secret until that Watch app exists.
    static func shouldTransmitPairingSecret() -> Bool {
        guard isActivated else { return false }
        let session = WCSession.default
        return session.isPaired && session.isWatchAppInstalled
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
        if let walkOwner = message.walkOwner {
            payload["walkOwner"] = walkOwner.rawValue
        }
        if let pairedMacID = message.pairedMacID {
            payload["pairedMacID"] = pairedMacID
        }
        if let pairedSecret = message.pairedSecret, shouldTransmitPairingSecret() {
            payload["pairedSecret"] = pairedSecret
        }
        if let pairedEpoch = message.pairedEpoch {
            payload["pairedEpoch"] = pairedEpoch
        }
        return payload
    }

    private static func enqueueSteps(_ message: CompanionWireMessage) {
        let count = message.count ?? 0
        if let send = stepPings.note(count) {
            emit(CompanionWireMessage(
                event: message.event,
                breakID: message.breakID,
                sentAt: message.sentAt,
                count: send,
                walkOwner: message.walkOwner
            ))
            return
        }
        scheduleStepFlush(message)
    }

    private static func scheduleStepFlush(_ message: CompanionWireMessage) {
        guard stepFlush == nil else { return }
        stepFlush = Task { @MainActor in
            try? await Task.sleep(for: .seconds(StepPingCoalescer.minInterval))
            stepFlush = nil
            guard let send = stepPings.flush() else { return }
            emit(CompanionWireMessage(
                event: message.event,
                breakID: message.breakID,
                sentAt: Date().timeIntervalSince1970,
                count: send,
                walkOwner: message.walkOwner
            ))
        }
    }

    private static func emit(_ message: CompanionWireMessage) {
        guard isActivated else { return }
        let session = WCSession.default
        let payload = dictionary(from: message)
        if session.isReachable {
            session.sendMessage(payload, replyHandler: nil, errorHandler: Self.sendFailureHandler(message))
        } else {
            transfer(message)
        }
    }

    nonisolated private static func sendFailureHandler(
        _ message: CompanionWireMessage
    ) -> (any Error) -> Void {
        { _ in
            Task { @MainActor in
                transfer(message)
            }
        }
    }
}

enum WatchConnectivityPayload {
    static func parsed(_ raw: [String: Any]) -> (
        event: String?,
        count: Int,
        breakID: Int,
        sentAt: Double,
        walkOwner: WalkOwner?,
        pairedMacID: String?,
        pairedSecret: String?,
        pairedEpoch: Int?
    ) {
        (
            raw["event"] as? String,
            raw["count"] as? Int ?? 0,
            raw["breakID"] as? Int ?? 0,
            raw["sentAt"] as? Double ?? 0,
            WalkOwner(rawValue: raw["walkOwner"] as? String ?? ""),
            raw["pairedMacID"] as? String,
            raw["pairedSecret"] as? String,
            raw["pairedEpoch"] as? Int
        )
    }
}
