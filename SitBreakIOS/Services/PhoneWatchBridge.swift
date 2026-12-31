import CoreBluetooth
import Foundation
import SitBreakCore
@preconcurrency import UserNotifications
@preconcurrency import WatchConnectivity

@MainActor
final class PhoneWatchBridge: NSObject, CompanionLinking, UNUserNotificationCenterDelegate, WCSessionDelegate {
    let session: BreakSessionModel

    var mailbox = WatchConnectivityMailbox()
    var routingStore = CompanionRoutingStore.load()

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
        let id = routingStore.update { $0.markStarted() }
        mailbox.send(event: "startBreak", breakID: id)
        // Replaces a due context. The watch treats this as the break starting now.
        mailbox.storeContext(event: "startBreak", dueAt: nil, stepTarget: session.settings.stepTarget, breakID: id)
    }

    func pingEndBreak() {
        let id = routingStore.routing.currentBreakID
        guard id > 0 else { return }
        routingStore.update { $0.markEnded(id: id) }
        mailbox.send(event: "endBreak", breakID: id)
        mailbox.storeContext(event: "endBreak", dueAt: nil, stepTarget: session.settings.stepTarget, breakID: id)
    }

    func pingSteps(_ count: Int) {
        let id = routingStore.routing.currentBreakID
        guard id > 0 else { return }
        mailbox.send(event: "steps", count: count, breakID: id)
    }

    func pingBreakDue(_ date: Date?, stepTarget: Int) {
        if let date {
            let id = routingStore.update { $0.ensureAlertID() }
            mailbox.storeContext(event: "breakDue", dueAt: date.timeIntervalSince1970, stepTarget: stepTarget, breakID: id)
        } else {
            routingStore.update { $0.invalidateAlert() }
            mailbox.storeContext(event: "breakDueClear", dueAt: nil, stepTarget: stepTarget, breakID: routingStore.routing.currentBreakID)
        }
    }

    func ensureAlertBreakID() -> Int {
        routingStore.update { $0.ensureAlertID() }
    }

    func shouldHonorNotification(breakID: Int, delivered: Date, macPhase: SitBreakPhase) -> Bool {
        let walking = session.phase == .walking || session.phase == .aptReset || session.phase == .sending
        return routingStore.update {
            $0.shouldHonorNotification(
                breakID: breakID,
                delivered: delivered,
                macPhase: macPhase,
                companionWalking: walking
            )
        }
    }

    func handle(event: String?, count: Int, breakID: Int) {
        let action = routingStore.update { $0.receive(event: event, count: count, breakID: breakID) }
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
}
