import CoreBluetooth
import Foundation
import SitBreakCore
@preconcurrency import UserNotifications
@preconcurrency import WatchConnectivity

@MainActor
final class PhoneWatchBridge: NSObject, CompanionLinking, UNUserNotificationCenterDelegate, WCSessionDelegate {
    let session: BreakSessionModel

    private var ready = false
    private var queued: [[String: Any]] = []
    private var latestContext: [String: Any]?
    private var routing = CompanionBreakRouting.load()

    @MainActor
    override init() {
        let session = BreakSessionModel()
        self.session = session
        super.init()
        session.attachCompanion(self)
        // Creating the central asks for Bluetooth. Wait until setup, unless iOS
        // has already decided, so a relaunch can restore the link.
        if CBManager.authorization != .notDetermined {
            session.onIdleAppear()
        }
    }

    func activate() {
        UNUserNotificationCenter.current().delegate = self
        guard WCSession.isSupported() else {
            session.watchCompanionStatus = .unsupported
            return
        }
        let wc = WCSession.default
        wc.delegate = self
        wc.activate()
    }

    func pingStartBreak() {
        let id = updateRouting { $0.markStarted() }
        send(event: "startBreak", breakID: id)
        // Replaces a due context. The watch treats this as the break starting now.
        storeContext(event: "startBreak", dueAt: nil, stepTarget: session.settings.stepTarget, breakID: id)
    }

    func pingEndBreak() {
        let id = routing.currentBreakID
        guard id > 0 else { return }
        updateRouting { $0.markEnded(id: id) }
        send(event: "endBreak", breakID: id)
        storeContext(event: "endBreak", dueAt: nil, stepTarget: session.settings.stepTarget, breakID: id)
    }

    func pingSteps(_ count: Int) {
        let id = routing.currentBreakID
        guard id > 0 else { return }
        send(event: "steps", count: count, breakID: id)
    }

    func pingBreakDue(_ date: Date?, stepTarget: Int) {
        if let date {
            let id = updateRouting { $0.ensureAlertID() }
            storeContext(event: "breakDue", dueAt: date.timeIntervalSince1970, stepTarget: stepTarget, breakID: id)
        } else {
            updateRouting { $0.invalidateAlert() }
            storeContext(event: "breakDueClear", dueAt: nil, stepTarget: stepTarget, breakID: routing.currentBreakID)
        }
    }

    func ensureAlertBreakID() -> Int {
        updateRouting { $0.ensureAlertID() }
    }

    func shouldHonorNotification(breakID: Int, delivered: Date, macPhase: SitBreakPhase) -> Bool {
        let walking = session.phase == .walking || session.phase == .aptReset || session.phase == .sending
        return updateRouting {
            $0.shouldHonorNotification(
                breakID: breakID,
                delivered: delivered,
                macPhase: macPhase,
                companionWalking: walking
            )
        }
    }

    @discardableResult
    private func updateRouting<T>(_ mutate: (inout CompanionBreakRouting) -> T) -> T {
        let result = mutate(&routing)
        routing.save()
        return result
    }

    /// Latest sit state for the watch. Application context replaces the queue, so a
    /// sleeping watch still gets the current due time instead of a delayed user-info transfer.
    private func storeContext(event: String, dueAt: TimeInterval?, stepTarget: Int, breakID: Int) {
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

    private func pushStoredContext() {
        guard ready, WCSession.isSupported(), let latestContext else { return }
        try? WCSession.default.updateApplicationContext(latestContext)
    }

    private func send(event: String, count: Int? = nil, breakID: Int) {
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

    private func flushQueued() {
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

    private func handle(event: String?, count: Int, breakID: Int) {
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
    }

    func handleNotificationAction(_ identifier: String, breakID: Int, delivered: Date) {
        guard shouldHonorNotification(breakID: breakID, delivered: delivered, macPhase: session.ble.remotePhase) else {
            return
        }
        switch identifier {
        case IOSBreakNotifier.startBreakAction, UNNotificationDefaultActionIdentifier:
            session.startBreak()
        case IOSBreakNotifier.openWatchAction:
            pingStartBreak()
        default:
            break
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .list])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let identifier = response.actionIdentifier
        let breakID = response.notification.request.content.userInfo["breakID"] as? Int ?? 0
        let delivered = response.notification.date
        completionHandler()
        Task { @MainActor in
            self.handleNotificationAction(identifier, breakID: breakID, delivered: delivered)
        }
    }

    nonisolated func session(
        _ session: WCSession,
        activationDidCompleteWith activationState: WCSessionActivationState,
        error: Error?
    ) {
        let isReady = activationState == .activated
        publishWatchState(from: session, activation: isReady ? .activated : .failed)
        Task { @MainActor in
            self.ready = isReady
            self.flushQueued()
            if isReady {
                self.pushStoredContext()
            }
        }
    }

    nonisolated func sessionWatchStateDidChange(_ session: WCSession) {
        publishWatchState(from: session, activation: Self.activation(from: session.activationState))
    }

    nonisolated func sessionDidBecomeInactive(_ session: WCSession) {
        publishWatchState(from: session, activation: .pending)
        Task { @MainActor in
            self.ready = false
        }
    }

    nonisolated func sessionDidDeactivate(_ session: WCSession) {
        publishWatchState(from: session, activation: .pending)
        Task { @MainActor in
            self.ready = false
            WCSession.default.activate()
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let event = message["event"] as? String
        let count = message["count"] as? Int ?? 0
        let breakID = message["breakID"] as? Int ?? 0
        let sentAt = message["sentAt"] as? Double ?? 0
        Task { @MainActor in
            guard self.isFresh(sentAt) else { return }
            self.handle(event: event, count: count, breakID: breakID)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let event = userInfo["event"] as? String
        let count = userInfo["count"] as? Int ?? 0
        let breakID = userInfo["breakID"] as? Int ?? 0
        let sentAt = userInfo["sentAt"] as? Double ?? 0
        Task { @MainActor in
            guard self.isFresh(sentAt) else { return }
            self.handle(event: event, count: count, breakID: breakID)
        }
    }

    private func isFresh(_ sentAt: Double) -> Bool {
        guard sentAt > 0 else { return false }
        return Date().timeIntervalSince1970 - sentAt <= 20 * 60
    }

    nonisolated private static func activation(from state: WCSessionActivationState) -> WatchConnectivityActivation {
        switch state {
        case .activated: .activated
        case .inactive: .pending
        default: .failed
        }
    }

    nonisolated private func publishWatchState(from session: WCSession, activation: WatchConnectivityActivation) {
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
