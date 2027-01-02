import Foundation
import SitBreakCore
import WatchConnectivity

extension PhoneWatchBridge {
    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let isReady = activationState == .activated
        publishWatchState(from: session, activation: isReady ? .activated : .failed)
        Task { @MainActor in
            self.mailbox.ready = isReady
            self.mailbox.flushQueued()
            if isReady {
                self.mailbox.pushStoredContext()
            }
        }
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        publishWatchState(from: session, activation: Self.activation(from: session.activationState))
        let pushSecret = session.activationState == .activated
            && session.isPaired
            && session.isWatchAppInstalled
        Task { @MainActor in
            guard pushSecret else { return }
            self.mailbox.notePairing(PairingCredentialStore.load())
        }
    }

    nonisolated func sessionReachabilityDidChange(_ session: WCSession) {
        publishWatchState(from: session, activation: Self.activation(from: session.activationState))
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {
        publishWatchState(from: session, activation: .pending)
        Task { @MainActor in
            self.mailbox.ready = false
        }
    }

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        publishWatchState(from: session, activation: .pending)
        Task { @MainActor in
            self.mailbox.ready = false
            WatchConnectivityClient.activate(delegate: self)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let parsed = WatchConnectivityPayload.parsed(message)
        Task { @MainActor in
            guard self.mailbox.isFresh(parsed.sentAt) else { return }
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
            guard self.mailbox.isFresh(parsed.sentAt) else { return }
            self.handle(
                event: parsed.event,
                count: parsed.count,
                breakID: parsed.breakID,
                walkOwner: parsed.walkOwner
            )
        }
    }

    nonisolated static func activation(from state: WCSessionActivationState) -> WatchConnectivityActivation {
        switch state {
        case .activated: .activated
        case .inactive: .pending
        default: .failed
        }
    }

    nonisolated func publishWatchState(from session: WCSession, activation: WatchConnectivityActivation) {
        let status = WatchCompanionStatus.resolve(
            isSupported: WCSession.isSupported(),
            isPaired: session.isPaired,
            isInstalled: session.isWatchAppInstalled,
            activation: activation
        )
        let reachability = WalkReachability(
            isPaired: session.isPaired,
            isWatchAppInstalled: session.isWatchAppInstalled,
            isReachable: session.isReachable
        )
        Task { @MainActor in
            self.session.watchCompanionStatus = status
            self.session.noteWatchReachability(reachability)
        }
    }
}
