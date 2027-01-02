import Foundation
import SitBreakCore
import WatchConnectivity

extension PhoneWatchBridge {
    func send(event: String, count: Int? = nil, breakID: Int) {
        guard WatchConnectivityClient.isSupported else { return }
        outbound.enqueue(event: event, count: count, breakID: breakID, walkOwner: session.walkOwner)
        flushQueued()
    }

    func flushQueued() {
        guard outbound.ready else { return }
        let batch = outbound.dequeueAll()
        for payload in batch {
            WatchConnectivityClient.send(payload)
        }
    }

    @discardableResult
    func handle(event: String?, count: Int, breakID: Int, walkOwner: WalkOwner? = nil) -> CompanionLinkAction? {
        if let walkOwner {
            session.notePeerOwner(walkOwner)
        }
        let action = updateRouting { $0.receive(event: event, count: count, breakID: breakID) }
        switch action {
        case .start:
            session.startBreak(fromRemote: true, declaredOwner: walkOwner)
        case .end:
            session.completeFromPeer()
        case .cancel:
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
        applyPairing(
            pairedMacID: context.pairedMacID,
            pairedSecret: context.pairedSecret,
            pairedEpoch: context.pairedEpoch
        )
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
            guard handle(
                event: "startBreak",
                count: 0,
                breakID: breakID,
                walkOwner: context.walkOwner
            ) == .start else { return }
            session.applyRemoteBreakStarted(stepTarget: stepTarget)
        case "endBreak":
            guard age <= WatchBreakContext.staleLimit else { return }
            guard handle(event: "endBreak", count: 0, breakID: breakID, walkOwner: context.walkOwner) == .end else { return }
            session.applyRemoteDue(nil, stepTarget: stepTarget)
        case "cancelBreak":
            guard age <= WatchBreakContext.staleLimit else { return }
            _ = handle(event: "cancelBreak", count: 0, breakID: breakID, walkOwner: context.walkOwner)
        default:
            break
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let parsed = WatchConnectivityPayload.parsed(message)
        Task { @MainActor in
            self.applyPairing(
                pairedMacID: parsed.pairedMacID,
                pairedSecret: parsed.pairedSecret,
                pairedEpoch: parsed.pairedEpoch
            )
            if parsed.event == "pair" || parsed.event == "unpair" { return }
            guard WatchBreakContext.isFresh(parsed.sentAt) else { return }
            self.handle(
                event: parsed.event,
                count: parsed.count,
                breakID: parsed.breakID,
                walkOwner: parsed.walkOwner
            )
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let parsed = WatchConnectivityPayload.parsed(userInfo)
        Task { @MainActor in
            self.applyPairing(
                pairedMacID: parsed.pairedMacID,
                pairedSecret: parsed.pairedSecret,
                pairedEpoch: parsed.pairedEpoch
            )
            if parsed.event == "pair" || parsed.event == "unpair" { return }
            guard WatchBreakContext.isFresh(parsed.sentAt) else { return }
            self.handle(
                event: parsed.event,
                count: parsed.count,
                breakID: parsed.breakID,
                walkOwner: parsed.walkOwner
            )
        }
    }

    func applyPairing(pairedMacID: String?, pairedSecret: String?, pairedEpoch: Int?) {
        guard let pairedMacID else { return }
        if pairedMacID.isEmpty {
            session.applyPairedCredentialFromPhone(nil, clears: true)
            return
        }
        let message = CompanionWireMessage(
            event: "pair",
            breakID: 0,
            pairedMacID: pairedMacID,
            pairedSecret: pairedSecret,
            pairedEpoch: pairedEpoch
        )
        session.applyPairedCredentialFromPhone(message.pairedCredential, clears: false)
    }
}
