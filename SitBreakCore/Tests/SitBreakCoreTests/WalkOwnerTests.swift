import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct WalkOwnerTests {
    private let reachable = WalkReachability(isPaired: true, isWatchAppInstalled: true, isReachable: true)
    private let none = WalkReachability()

    @Test func watchReachableMeansWatchOwns() {
        #expect(WalkOwnerPolicy.start(device: .phone, reachability: reachable) == .watch)
        #expect(WalkOwnerPolicy.start(device: .watch, reachability: reachable) == .watch)
        let decision = WalkOwnerDecision(owner: .watch)
        #expect(decision.isCounting(on: .watch))
        #expect(!decision.isCounting(on: .phone))
    }

    @Test func noWatchMeansPhoneOwns() {
        #expect(WalkOwnerPolicy.start(device: .phone, reachability: none) == .phone)
        #expect(WalkOwnerPolicy.start(device: .phone, reachability: WalkReachability(isPaired: true, isWatchAppInstalled: true, isReachable: false)) == .phone)
        #expect(WalkOwnerPolicy.start(device: .phone, reachability: WalkReachability(isPaired: true, isWatchAppInstalled: false, isReachable: true)) == .phone)
        let decision = WalkOwnerDecision(owner: .phone)
        #expect(decision.isCounting(on: .phone))
        #expect(!decision.isCounting(on: .watch))
    }

    @Test func watchDropMidWalkHandsPhoneCarriedSteps() {
        #expect(
            WalkOwnerPolicy.considerHandover(
                current: .watch,
                watchReachable: false,
                silentFor: 9,
                macLocked: true,
                lastKnownSteps: 40
            ) == nil
        )
        let taken = WalkOwnerPolicy.considerHandover(
            current: .watch,
            watchReachable: false,
            silentFor: 10,
            macLocked: true,
            lastKnownSteps: 40
        )
        #expect(taken?.owner == .phone)
        #expect(taken?.carriedSteps == 40)
        let seeded = BreakWalkMerge.baseline(carried: taken?.carriedSteps ?? 0, remoteLiveSteps: 12, stepTarget: 150)
        #expect(seeded.baseline == 40)
    }

    @Test func watchAppearingMidPhoneWalkDoesNotSteal() {
        #expect(WalkOwnerPolicy.watchAppeared(current: .phone) == .phone)
        #expect(WalkOwnerPolicy.applyPeerOwner(current: .phone, declared: .watch) == .phone)
        #expect(
            WalkOwnerPolicy.startFromPeer(device: .watch, declaredOwner: .phone, reachability: reachable) == .phone
        )
        #expect(
            WalkOwnerPolicy.considerHandover(
                current: .phone,
                watchReachable: false,
                silentFor: 30,
                macLocked: true,
                lastKnownSteps: 80
            ) == nil
        )
    }

    @Test func onlyCountingDeviceSendsOneUnlock() {
        var watch = WalkOwnerDecision(owner: .watch)
        #expect(watch.shouldSendUnlock(on: .watch))
        #expect(!watch.shouldSendUnlock(on: .phone))
        watch = watch.notingUnlockSent()
        #expect(!watch.shouldSendUnlock(on: .watch))
        #expect(!watch.shouldSendUnlock(on: .phone))

        var phone = WalkOwnerDecision(owner: .phone)
        #expect(phone.shouldSendUnlock(on: .phone))
        #expect(!phone.shouldSendUnlock(on: .watch))
        phone = phone.notingUnlockSent()
        #expect(!phone.shouldSendUnlock(on: .phone))
    }

    @Test func peerDeclaredOwnerWinsOnStart() {
        #expect(
            WalkOwnerPolicy.startFromPeer(device: .watch, declaredOwner: .watch, reachability: none) == .watch
        )
        #expect(
            WalkOwnerPolicy.applyPeerOwner(current: .watch, declared: .phone) == .phone
        )
    }

    @Test func freshWatchStartWithoutPeerStillOwns() {
        #expect(
            WalkOwnerPolicy.startFromPeer(device: .watch, declaredOwner: nil, reachability: none) == .watch
        )
    }

    @Test func handoverRunsEvenAfterStepTargetIsMet() {
        let taken = WalkOwnerPolicy.considerHandover(
            current: .watch,
            watchReachable: false,
            silentFor: 10,
            macLocked: true,
            lastKnownSteps: 150
        )
        #expect(taken?.owner == .phone)
        #expect(taken?.carriedSteps == 150)
        #expect(
            WalkOwnerPolicy.considerHandover(
                current: .watch,
                watchReachable: false,
                silentFor: 10,
                macLocked: false,
                lastKnownSteps: 150
            ) == nil
        )
        #expect(
            WalkOwnerPolicy.considerHandover(
                current: .watch,
                watchReachable: true,
                silentFor: 30,
                macLocked: true,
                lastKnownSteps: 150
            ) == nil
        )
    }
}
