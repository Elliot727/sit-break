import Foundation
import SitBreakCore
@preconcurrency import WatchConnectivity

extension PhoneWatchBridge {
    func send(event: String, count: Int? = nil, breakID: Int) {
        guard WCSession.isSupported() else { return }
        outbound.enqueue(event: event, count: count, breakID: breakID)
        flushQueued()
    }

    func flushQueued() {
        guard outbound.ready else { return }
        let wc = WCSession.default
        let batch = outbound.dequeueAll()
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

    @discardableResult
    func handle(event: String?, count: Int, breakID: Int) -> CompanionLinkAction? {
        let action = updateRouting { $0.receive(event: event, count: count, breakID: breakID) }
        switch action {
        case .start:
            session.startBreak(fromRemote: true, relayToMac: true)
        case .end:
            session.cancelBreak(fromRemote: true)
        case .steps(let count):
            session.adoptSteps(count)
        case nil:
            break
        }
        return action
    }

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let isReady = activationState == .activated
        let context = WatchBreakContext.from(session.receivedApplicationContext)
        Task { @MainActor in
            self.outbound.ready = isReady
            self.flushQueued()
            if isReady, context.event != nil {
                self.applyContext(context)
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let context = WatchBreakContext.from(applicationContext)
        Task { @MainActor in
            self.applyContext(context)
        }
    }

    /// Arms the watch's own notification from the phone's latest sit state.
    /// A start older than 20 minutes is ignored so a stale context does not alert late.
    func applyContext(_ context: WatchBreakContext) {
        let event = context.event
        let breakID = context.breakID
        let stepTarget = context.stepTarget ?? session.settings.stepTarget
        let dueAt = context.dueAt
        let age = context.age
        switch event {
        case "breakDue":
            session.applyRemoteDue(dueAt.map { Date(timeIntervalSince1970: $0) }, stepTarget: stepTarget)
        case "breakDueClear":
            guard age <= WatchBreakContext.staleLimit else { return }
            session.applyRemoteDue(nil, stepTarget: stepTarget)
        case "startBreak":
            guard age <= WatchBreakContext.staleLimit else { return }
            guard handle(event: "startBreak", count: 0, breakID: breakID) == .start else { return }
            session.applyRemoteBreakStarted(stepTarget: stepTarget)
        case "endBreak":
            guard age <= WatchBreakContext.staleLimit else { return }
            guard handle(event: "endBreak", count: 0, breakID: breakID) == .end else { return }
            session.applyRemoteDue(nil, stepTarget: stepTarget)
        default:
            break
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let event = message["event"] as? String
        let count = message["count"] as? Int ?? 0
        let breakID = message["breakID"] as? Int ?? 0
        let sentAt = message["sentAt"] as? Double ?? 0
        Task { @MainActor in
            guard WatchBreakContext.isFresh(sentAt) else { return }
            self.handle(event: event, count: count, breakID: breakID)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let event = userInfo["event"] as? String
        let count = userInfo["count"] as? Int ?? 0
        let breakID = userInfo["breakID"] as? Int ?? 0
        let sentAt = userInfo["sentAt"] as? Double ?? 0
        Task { @MainActor in
            guard WatchBreakContext.isFresh(sentAt) else { return }
            self.handle(event: event, count: count, breakID: breakID)
        }
    }
}
