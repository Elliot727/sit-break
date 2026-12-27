import Foundation
import SitBreakCore
@preconcurrency import UserNotifications
@preconcurrency import WatchConnectivity

@MainActor
final class PhoneWatchBridge: NSObject, CompanionLinking, WCSessionDelegate, UNUserNotificationCenterDelegate {
    let session: BreakSessionModel

    private var ready = false
    private var queued: [[String: Any]] = []
    private var nextBreakID = 0
    /// Break id from the phone that this watch is currently in, if the phone started it.
    private var openPeerBreakID = 0
    /// Highest break id from the phone that this watch has already ended.
    private var closedPeerBreakID = 0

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
        nextBreakID += 1
        send(event: "startBreak", breakID: nextBreakID)
    }

    func pingEndBreak() {
        if openPeerBreakID > closedPeerBreakID {
            closedPeerBreakID = openPeerBreakID
        }
        send(event: "endBreak", breakID: nextBreakID)
    }

    func pingSteps(_ count: Int) {
        send(event: "steps", count: count, breakID: nextBreakID)
    }

    /// The phone owns the due time. Echoing it back would loop the two devices.
    func pingBreakDue(_ date: Date?, stepTarget: Int) {}

    private func send(event: String, count: Int? = nil, breakID: Int) {
        var payload: [String: Any] = ["event": event, "breakID": breakID]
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
        if event == "endBreak" {
            if breakID > closedPeerBreakID {
                closedPeerBreakID = breakID
            }
            session.cancelBreak(fromRemote: true)
            return
        }
        if breakID > 0, breakID <= closedPeerBreakID {
            return
        }
        switch event {
        case "startBreak":
            if breakID > openPeerBreakID {
                openPeerBreakID = breakID
            }
            session.startBreak(fromRemote: true, relayToMac: true)
        case "steps":
            session.adoptSteps(count)
        default:
            break
        }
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
            handle(event: "startBreak", count: 0, breakID: breakID)
            session.applyRemoteBreakStarted(stepTarget: stepTarget)
        case "endBreak":
            guard age <= 20 * 60 else { return }
            handle(event: "endBreak", count: 0, breakID: breakID)
            session.applyRemoteDue(nil, stepTarget: stepTarget)
        default:
            break
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
        let event = message["event"] as? String
        let count = message["count"] as? Int ?? 0
        let breakID = message["breakID"] as? Int ?? 0
        Task { @MainActor in
            self.handle(event: event, count: count, breakID: breakID)
        }
    }

    nonisolated func session(_ session: WCSession, didReceiveUserInfo userInfo: [String: Any] = [:]) {
        let event = userInfo["event"] as? String
        let count = userInfo["count"] as? Int ?? 0
        let breakID = userInfo["breakID"] as? Int ?? 0
        Task { @MainActor in
            self.handle(event: event, count: count, breakID: breakID)
        }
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
        completionHandler()
        Task { @MainActor in
            self.session.startBreak()
        }
    }
}
