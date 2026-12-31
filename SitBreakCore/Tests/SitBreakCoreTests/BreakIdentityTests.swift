import XCTest
@testable import SitBreakCore

final class BreakIdentityTests: XCTestCase {
    func testNextDoesNotRestartAtOne() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        XCTAssertEqual(BreakIdentity.next(previous: 0, now: now), 1_700_000_001)
        XCTAssertEqual(BreakIdentity.next(previous: 1_700_000_050, now: now), 1_700_000_051)
        XCTAssertEqual(BreakIdentity.next(previous: UInt32(9), now: now), 1_700_000_001)
        XCTAssertEqual(BreakIdentity.nextWire(previous: 0), 1)
        XCTAssertEqual(BreakIdentity.nextWire(previous: 99), 100)
        XCTAssertEqual(BreakIdentity.nextWire(previous: 65_535), 1)
    }

    func testRoutingIgnoresClosedPeerIdsAfterRelaunch() {
        var routing = CompanionBreakRouting(lastIssuedID: 40, closedPeerID: 40)
        XCTAssertNil(routing.receive(event: "startBreak", count: 0, breakID: 1))
        XCTAssertEqual(routing.receive(event: "startBreak", count: 0, breakID: 41), .start)
        XCTAssertEqual(routing.openPeerID, 41)
    }

    func testRoutingIssuesUnixBasedIds() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let first = routing.markStarted(now: now)
        XCTAssertEqual(first, 1_700_000_001)
        XCTAssertEqual(routing.markStarted(now: now), first)
        routing.markEnded(id: first)
        let second = routing.markStarted(now: now)
        XCTAssertGreaterThan(second, first)
    }

    func testStaleNotificationDoesNotStartWhileIdle() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let id = routing.ensureAlertID(now: now)
        routing.markEnded(id: id)
        XCTAssertFalse(
            routing.shouldHonorNotification(
                breakID: id,
                delivered: now,
                macPhase: .sitting,
                now: now.addingTimeInterval(60)
            )
        )
        XCTAssertTrue(
            routing.shouldHonorNotification(
                breakID: id,
                delivered: now,
                macPhase: .activeBreak,
                now: now.addingTimeInterval(60)
            )
        )
    }

    func testCurrentDueNotificationStartsAWalk() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let id = routing.ensureAlertID(now: now)
        XCTAssertTrue(
            routing.shouldHonorNotification(
                breakID: id,
                delivered: now,
                macPhase: .sitting,
                now: now
            )
        )
        XCTAssertFalse(
            routing.shouldHonorNotification(
                breakID: 0,
                delivered: now,
                macPhase: .idle,
                now: now
            )
        )
    }

    func testOldBannerWithoutMatchingIdIsIgnored() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        _ = routing.ensureAlertID(now: now)
        XCTAssertFalse(
            routing.shouldHonorNotification(
                breakID: 12,
                delivered: now.addingTimeInterval(-20 * 60),
                macPhase: .idle,
                now: now
            )
        )
    }

    func testUnlockRequiresMatchingBreakId() {
        var gate = BreakUnlockGate()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        gate.enterActiveBreak(now: now)
        let current = UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: gate.currentBreakID)
        let delayed = UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: 99)
        XCTAssertTrue(gate.accepts(current, phase: .activeBreak, stepTarget: 150, now: now))
        XCTAssertFalse(gate.accepts(delayed, phase: .activeBreak, stepTarget: 150, now: now))
        XCTAssertFalse(
            gate.accepts(
                UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: 0),
                phase: .activeBreak,
                stepTarget: 150,
                now: now
            )
        )
        gate.noteAccepted(now: now)
        let later = now.addingTimeInterval(10)
        XCTAssertTrue(gate.accepts(current, phase: .sitting, stepTarget: 150, now: later))
        gate.enterActiveBreak(now: later)
        XCTAssertFalse(gate.accepts(current, phase: .activeBreak, stepTarget: 150, now: later))
        XCTAssertTrue(
            gate.accepts(
                UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: gate.currentBreakID),
                phase: .activeBreak,
                stepTarget: 150,
                now: later
            )
        )
    }

    func testWalkUnlockKeepsTheAttachedLockId() {
        var walk = WalkUnlockIdentity()
        walk.noteStatus(breakID: 11, phase: .sitting)
        walk.attach(macPhase: .sitting)
        XCTAssertEqual(walk.unlockBreakID, 0)
        walk.noteStatus(breakID: 11, phase: .activeBreak)
        XCTAssertEqual(walk.unlockBreakID, 11)
        walk.noteStatus(breakID: 12, phase: .activeBreak)
        XCTAssertEqual(walk.unlockBreakID, 11)
        walk.attach(macPhase: .activeBreak)
        XCTAssertEqual(walk.unlockBreakID, 12)
        walk.noteStatus(breakID: 13, phase: .activeBreak)
        XCTAssertEqual(walk.unlockBreakID, 12)
    }

    func testOrphanWalkBannerDoesNotStartWhileMacIsSitting() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let id = routing.markStarted(now: now)
        XCTAssertFalse(
            routing.shouldHonorNotification(
                breakID: id,
                delivered: now,
                macPhase: .sitting,
                companionWalking: false,
                now: now
            )
        )
        XCTAssertFalse(routing.walkActive)
        let next = routing.ensureAlertID(now: now)
        XCTAssertGreaterThan(next, id)
        XCTAssertTrue(
            routing.shouldHonorNotification(
                breakID: next,
                delivered: now,
                macPhase: .sitting,
                companionWalking: false,
                now: now
            )
        )
    }

    func testLoadClosesOrphanWalk() {
        let defaults = UserDefaults(suiteName: "sitbreak.tests.orphan")!
        defaults.removePersistentDomain(forName: "sitbreak.tests.orphan")
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        routing.markStarted(now: now)
        routing.save(to: defaults)
        let loaded = CompanionBreakRouting.load(from: defaults)
        XCTAssertFalse(loaded.walkActive)
        XCTAssertEqual(loaded.closedPeerID, routing.currentBreakID)
    }

    func testDueClearDuringWalkKeepsTheToken() {
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let id = routing.markStarted(now: now)
        routing.invalidateAlert()
        XCTAssertEqual(routing.currentAlertID, id)
        XCTAssertTrue(routing.walkActive)
    }

    func testRoutingPersistenceRoundTrip() throws {
        let defaults = UserDefaults(suiteName: "sitbreak.tests.routing")!
        defaults.removePersistentDomain(forName: "sitbreak.tests.routing")
        var routing = CompanionBreakRouting()
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        routing.markEnded(id: routing.markStarted(now: now))
        routing.save(to: defaults)
        let loaded = CompanionBreakRouting.load(from: defaults)
        XCTAssertEqual(loaded.closedPeerID, routing.closedPeerID)
        XCTAssertEqual(loaded.lastIssuedID, routing.lastIssuedID)
        XCTAssertNil(loaded.receive(event: "endBreak", count: 0, breakID: loaded.closedPeerID))
    }
}
