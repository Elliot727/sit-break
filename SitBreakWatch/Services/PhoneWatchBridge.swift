import Foundation
import SitBreakCore
@preconcurrency import UserNotifications
@preconcurrency import WatchConnectivity

@MainActor
final class PhoneWatchBridge: NSObject, CompanionLinking, WCSessionDelegate, UNUserNotificationCenterDelegate {
    let session: BreakSessionModel

    var outbound = WatchCompanionOutbound()
    var routing = CompanionBreakRouting.load()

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
    func updateRouting<T>(_ mutate: (inout CompanionBreakRouting) -> T) -> T {
        let result = mutate(&routing)
        routing.save()
        return result
    }
}
