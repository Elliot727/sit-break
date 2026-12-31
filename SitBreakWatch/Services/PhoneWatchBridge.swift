import Foundation
import SitBreakCore
@preconcurrency import UserNotifications
@preconcurrency import WatchConnectivity

@MainActor
final class PhoneWatchBridge: NSObject, CompanionLinking, WCSessionDelegate, UNUserNotificationCenterDelegate {
    let session: BreakSessionModel

    private var ready = false
    private var queued: [[String: Any]] = []
    private var routing = CompanionBreakRouting.load()

    @MainActor
    override init() {
        let session = BreakSessionModel()
        self.session = session
        super.init()
        session.attachCompanion(self)
        session.onIdleAppear()
    }

    func activate() {
        UNUserNotificationCenter.current().delegate = self
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
        guard WCSession.isSupported() else { return }
        let wc = WCSession.default
        wc.delegate = self
        wc.activate()
    }

    func pingStartBreak() {
        let id = updateRouting { $0.markStarted() }
        send(event: "startBreak", breakID: id)
    }

    func pingEndBreak() {
        let id = routing.currentBreakID
        guard id > 0 else { return }
        updateRouting { $0.markEnded(id: id) }
        send(event: "endBreak", breakID: id)
    }

    func pingSteps(_ count: Int) {
        let id = routing.currentBreakID
        guard id > 0 else { return }
        send(event: "steps", count: count, breakID: id)
    }

    /// The phone owns the due time. Echoing it back would loop the two devices.
    func pingBreakDue(_ date: Date?, stepTarget: Int) {
        if date == nil {
            updateRouting { $0.invalidateAlert() }
        } else {
            updateRouting { _ = $0.ensureAlertID() }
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

    @discardableResult
    private func handle(event: String?, count: Int, breakID: Int) -> CompanionLinkAction? {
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
        let context = Self.breakContext(from: session.receivedApplicationContext)
        Task { @MainActor in
            self.ready = isReady
            self.flushQueued()
            if isReady, context.event != nil {
                self.applyContext(context)
            }
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveApplicationContext applicationContext: [String: Any]) {
        let context = Self.breakContext(from: applicationContext)
        Task { @MainActor in
            self.applyContext(context)
        }
    }

    private struct BreakContext: Sendable {
        var event: String?
        var sentAt: Double
        var breakID: Int
        var stepTarget: Int?
        var dueAt: Double?
    }

    private nonisolated static func breakContext(from context: [String: Any]) -> BreakContext {
        BreakContext(
            event: context["event"] as? String,
            sentAt: context["sentAt"] as? Double ?? 0,
            breakID: context["breakID"] as? Int ?? 0,
            stepTarget: context["stepTarget"] as? Int,
            dueAt: context["dueAt"] as? Double
        )
    }

    /// Arms the watch's own notification from the phone's latest sit state.
    /// A start older than 20 minutes is ignored so a stale context does not alert late.
    private func applyContext(_ context: BreakContext) {
        let event = context.event
        let sentAt = context.sentAt
        let breakID = context.breakID
        let stepTarget = context.stepTarget ?? session.settings.stepTarget
        let dueAt = context.dueAt
        let age = sentAt > 0 ? Date().timeIntervalSince1970 - sentAt : TimeInterval.greatestFiniteMagnitude
        switch event {
        case "breakDue":
            session.applyRemoteDue(dueAt.map { Date(timeIntervalSince1970: $0) }, stepTarget: stepTarget)
        case "breakDueClear":
            guard age <= 20 * 60 else { return }
            session.applyRemoteDue(nil, stepTarget: stepTarget)
        case "startBreak":
            guard age <= 20 * 60 else { return }
            guard handle(event: "startBreak", count: 0, breakID: breakID) == .start else { return }
            session.applyRemoteBreakStarted(stepTarget: stepTarget)
        case "endBreak":
            guard age <= 20 * 60 else { return }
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

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let breakID = response.notification.request.content.userInfo["breakID"] as? Int ?? 0
        let delivered = response.notification.date
        completionHandler()
        Task { @MainActor in
            guard self.shouldHonorNotification(
                breakID: breakID,
                delivered: delivered,
                macPhase: self.session.ble.remotePhase
            ) else { return }
            self.session.startBreak()
        }
    }
}
