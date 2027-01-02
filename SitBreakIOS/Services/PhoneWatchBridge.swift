import CoreBluetooth
import Foundation
import SitBreakCore
import UserNotifications
import WatchConnectivity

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
        guard WatchConnectivityClient.isSupported else {
            session.watchCompanionStatus = .unsupported
            return
        }
        WatchConnectivityClient.activate(delegate: self)
    }

    func pingStartBreak() {
        let id = routingStore.update { $0.markStarted() }
        let owner = session.walkOwner
        mailbox.send(event: "startBreak", breakID: id, walkOwner: owner)
        // Replaces a due context. The watch treats this as the break starting now.
        mailbox.storeContext(
            event: "startBreak",
            dueAt: nil,
            stepTarget: session.settings.stepTarget,
            breakID: id,
            walkOwner: owner
        )
    }

    func pingEndBreak() {
        let id = routingStore.routing.currentBreakID
        guard id > 0 else { return }
        routingStore.update { $0.markEnded(id: id) }
        mailbox.send(event: "endBreak", breakID: id, walkOwner: session.walkOwner)
        mailbox.storeContext(
            event: "endBreak",
            dueAt: nil,
            stepTarget: session.settings.stepTarget,
            breakID: id,
            walkOwner: session.walkOwner
        )
    }

    func pingCancelBreak() {
        let id = routingStore.routing.currentBreakID
        guard id > 0 else { return }
        routingStore.update { $0.markEnded(id: id) }
        mailbox.send(event: "cancelBreak", breakID: id, walkOwner: session.walkOwner)
        mailbox.storeContext(
            event: "cancelBreak",
            dueAt: nil,
            stepTarget: session.settings.stepTarget,
            breakID: id,
            walkOwner: session.walkOwner
        )
    }

    func pingSteps(_ count: Int) {
        let id = routingStore.routing.currentBreakID
        guard id > 0 else { return }
        mailbox.send(event: "steps", count: count, breakID: id, walkOwner: session.walkOwner)
    }

    func pingPairing(_ credential: PairedMacCredential?) {
        mailbox.notePairing(credential)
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

    func handle(event: String?, count: Int, breakID: Int, walkOwner: WalkOwner? = nil) {
        if let walkOwner {
            session.notePeerOwner(walkOwner)
        }
        let action = routingStore.update { $0.receive(event: event, count: count, breakID: breakID) }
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
    }
}
