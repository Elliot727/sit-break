import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct BreakIdentityTests {
    @Test(arguments: [
        (previous: UInt32(0), expected: UInt32(1_700_000_001)),
        (previous: 1_700_000_050, expected: 1_700_000_051),
        (previous: 9, expected: 1_700_000_001),
    ])
    func nextDoesNotRestartAtOne(previous: UInt32, expected: UInt32) {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        #expect(BreakIdentity.next(previous: previous, now: now) == expected)
    }

    @Test(arguments: [
        (previous: UInt32(0), expected: UInt32(1)),
        (previous: 99, expected: 100),
        (previous: 65_535, expected: 1),
    ])
    func nextWireDoesNotRestartAtOne(previous: UInt32, expected: UInt32) {
        #expect(BreakIdentity.nextWire(previous: previous) == expected)
    }

    @Test func routingIgnoresClosedPeerIdsAfterRelaunch() {
        var routing = CompanionBreakRouting(lastIssuedID: 40, closedPeerID: 40)
        let ignored = routing.receive(event: "startBreak", count: 0, breakID: 1)
        #expect(ignored == nil)
        let started = routing.receive(event: "startBreak", count: 0, breakID: 41)
        #expect(started == .start)
        #expect(routing.openPeerID == 41)
    }

    @Test func routingIssuesUnixBasedIds() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let first = routing.markStarted(now: now)
        #expect(first == 1_700_000_001)
        let again = routing.markStarted(now: now)
        #expect(again == first)
        routing.markEnded(id: first)
        let second = routing.markStarted(now: now)
        #expect(second > first)
    }

    @Test func staleNotificationDoesNotStartWhileIdle() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let id = routing.ensureAlertID(now: now)
        routing.markEnded(id: id)
        let sitting = routing.shouldHonorNotification(
            breakID: id,
            delivered: now,
            macPhase: .sitting,
            now: now.addingTimeInterval(60)
        )
        #expect(!sitting)
        let walking = routing.shouldHonorNotification(
            breakID: id,
            delivered: now,
            macPhase: .activeBreak,
            now: now.addingTimeInterval(60)
        )
        #expect(walking)
    }

    @Test func currentDueNotificationStartsAWalk() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let id = routing.ensureAlertID(now: now)
        let currentDue = routing.shouldHonorNotification(
            breakID: id,
            delivered: now,
            macPhase: .sitting,
            now: now
        )
        #expect(currentDue)
        let zeroId = routing.shouldHonorNotification(
            breakID: 0,
            delivered: now,
            macPhase: .idle,
            now: now
        )
        #expect(!zeroId)
    }

    @Test func oldBannerWithoutMatchingIdIsIgnored() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        _ = routing.ensureAlertID(now: now)
        let oldBanner = routing.shouldHonorNotification(
            breakID: 12,
            delivered: now.addingTimeInterval(-20 * 60),
            macPhase: .idle,
            now: now
        )
        #expect(!oldBanner)
    }

    @Test func unlockRequiresMatchingBreakId() {
        var gate = BreakUnlockGate()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        gate.enterActiveBreak(now: now)
        let current = UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: gate.currentBreakID)
        let delayed = UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: 99)
        #expect(gate.accepts(current, phase: .activeBreak, stepTarget: 150, now: now))
        #expect(!gate.accepts(delayed, phase: .activeBreak, stepTarget: 150, now: now))
        #expect(
            !gate.accepts(
                UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: 0),
                phase: .activeBreak,
                stepTarget: 150,
                now: now
            )
        )
        gate.noteAccepted(now: now)
        let later = now.addingTimeInterval(10)
        #expect(gate.accepts(current, phase: .sitting, stepTarget: 150, now: later))
        gate.enterActiveBreak(now: later)
        #expect(!gate.accepts(current, phase: .activeBreak, stepTarget: 150, now: later))
        #expect(
            gate.accepts(
                UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: gate.currentBreakID),
                phase: .activeBreak,
                stepTarget: 150,
                now: later
            )
        )
    }

    @Test func walkUnlockKeepsTheAttachedLockId() {
        var walk = WalkUnlockIdentity()
        walk.noteStatus(breakID: 11, phase: .sitting)
        walk.attach(macPhase: .sitting)
        #expect(walk.unlockBreakID == 0)
        walk.noteStatus(breakID: 11, phase: .activeBreak)
        #expect(walk.unlockBreakID == 11)
        walk.noteStatus(breakID: 12, phase: .activeBreak)
        #expect(walk.unlockBreakID == 11)
        walk.attach(macPhase: .activeBreak)
        #expect(walk.unlockBreakID == 12)
        walk.noteStatus(breakID: 13, phase: .activeBreak)
        #expect(walk.unlockBreakID == 12)
    }

    @Test func orphanWalkBannerDoesNotStartWhileMacIsSitting() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let id = routing.markStarted(now: now)
        let orphan = routing.shouldHonorNotification(
            breakID: id,
            delivered: now,
            macPhase: .sitting,
            companionWalking: false,
            now: now
        )
        #expect(!orphan)
        #expect(!routing.walkActive)
        let next = routing.ensureAlertID(now: now)
        #expect(next > id)
        let nextDue = routing.shouldHonorNotification(
            breakID: next,
            delivered: now,
            macPhase: .sitting,
            companionWalking: false,
            now: now
        )
        #expect(nextDue)
    }

    @Test func loadClosesOrphanWalk() {
        let defaults = UserDefaults(suiteName: "sitbreak.tests.orphan")!
        defaults.removePersistentDomain(forName: "sitbreak.tests.orphan")
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        routing.markStarted(now: now)
        routing.save(to: defaults)
        let loaded = CompanionBreakRouting.load(from: defaults)
        #expect(!loaded.walkActive)
        #expect(loaded.closedPeerID == routing.currentBreakID)
    }

    @Test func dueClearDuringWalkKeepsTheToken() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let id = routing.markStarted(now: now)
        routing.invalidateAlert()
        #expect(routing.currentAlertID == id)
        #expect(routing.walkActive)
    }

    @Test func receiveIgnoresUnknownAndClosedEvents() {
        var routing = CompanionBreakRouting(lastIssuedID: 10, closedPeerID: 10)
        let zeroStart = routing.receive(event: "startBreak", count: 0, breakID: 0)
        #expect(zeroStart == nil)
        let closedEnd = routing.receive(event: "endBreak", count: 0, breakID: 9)
        #expect(closedEnd == nil)
        let ping = routing.receive(event: "ping", count: 0, breakID: 11)
        #expect(ping == nil)
        let steps = routing.receive(event: "steps", count: 40, breakID: 11)
        #expect(steps == .steps(40))
        let ended = routing.receive(event: "endBreak", count: 0, breakID: 11)
        #expect(ended == .end)
        let duplicateEnd = routing.receive(event: "endBreak", count: 0, breakID: 11)
        #expect(duplicateEnd == nil)
        var cancelRouting = CompanionBreakRouting(lastIssuedID: 10, closedPeerID: 10)
        let cancelled = cancelRouting.receive(event: "cancelBreak", count: 0, breakID: 11)
        #expect(cancelled == .cancel)
        #expect(cancelRouting.receive(event: "cancelBreak", count: 0, breakID: 11) == nil)
        routing.markEnded(id: 0)
        #expect(routing.closedPeerID == 11)
    }

    @Test func closeOrphanWalkWithoutAnIdClearsTheFlag() {
        var routing = CompanionBreakRouting(walkActive: true)
        let closed = routing.closeOrphanWalk()
        #expect(closed)
        #expect(!routing.walkActive)
        let alreadyClosed = routing.closeOrphanWalk()
        #expect(!alreadyClosed)
    }

    @Test func loadFallsBackWhenJSONIsCorrupt() {
        let suite = "sitbreak.tests.routing.corrupt"
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        defaults.set(Data("nope".utf8), forKey: CompanionBreakRouting.defaultsKey)
        let loaded = CompanionBreakRouting.load(from: defaults)
        #expect(loaded.lastIssuedID == 0)
        #expect(!loaded.walkActive)
    }

    @Test func routingPersistenceRoundTrip() {
        let defaults = UserDefaults(suiteName: "sitbreak.tests.routing")!
        defaults.removePersistentDomain(forName: "sitbreak.tests.routing")
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        routing.markEnded(id: routing.markStarted(now: now))
        routing.save(to: defaults)
        var loaded = CompanionBreakRouting.load(from: defaults)
        #expect(loaded.closedPeerID == routing.closedPeerID)
        #expect(loaded.lastIssuedID == routing.lastIssuedID)
        let endAction = loaded.receive(event: "endBreak", count: 0, breakID: loaded.closedPeerID)
        #expect(endAction == nil)
    }
}
