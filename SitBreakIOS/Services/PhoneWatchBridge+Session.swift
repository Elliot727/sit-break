import Foundation
import SitBreakCore
@preconcurrency import WatchConnectivity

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
            WCSession.default.activate()
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let event = message["event"] as? String
        let count = message["count"] as? Int ?? 0
        let breakID = message["breakID"] as? Int ?? 0
        let sentAt = message["sentAt"] as? Double ?? 0
        Task { @MainActor in
            guard self.mailbox.isFresh(sentAt) else { return }
            self.handle(event: event, count: count, breakID: breakID)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let event = userInfo["event"] as? String
        let count = userInfo["count"] as? Int ?? 0
        let breakID = userInfo["breakID"] as? Int ?? 0
        let sentAt = userInfo["sentAt"] as? Double ?? 0
        Task { @MainActor in
            guard self.mailbox.isFresh(sentAt) else { return }
            self.handle(event: event, count: count, breakID: breakID)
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
        Task { @MainActor in
            self.session.watchCompanionStatus = status
        }
    }
}
