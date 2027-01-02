import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct WalkOwnerTests {
    private let installed = WalkReachability(isPaired: true, isWatchAppInstalled: true, isReachable: false)
    private let reachable = WalkReachability(isPaired: true, isWatchAppInstalled: true, isReachable: true)
    private let none = WalkReachability()

    @Test func pairedInstalledWatchOwnsEvenIfUnreachable() {
        #expect(WalkOwnerPolicy.start(device: .phone, reachability: installed) == .watch)
        #expect(WalkOwnerPolicy.start(device: .phone, reachability: reachable) == .watch)
        #expect(WalkOwnerPolicy.start(device: .watch, reachability: installed) == .watch)
        let decision = WalkOwnerDecision(owner: .watch)
        #expect(decision.isCounting(on: .watch))
        #expect(!decision.isCounting(on: .phone))
    }

    @Test func noWatchMeansPhoneOwns() {
        #expect(WalkOwnerPolicy.start(device: .phone, reachability: none) == .phone)
        #expect(WalkOwnerPolicy.start(device: .phone, reachability: WalkReachability(isPaired: true, isWatchAppInstalled: false, isReachable: true)) == .phone)
        let decision = WalkOwnerDecision(owner: .phone)
        #expect(decision.isCounting(on: .phone))
        #expect(!decision.isCounting(on: .watch))
    }

    @Test func watchClaimBeatsPhoneOwner() {
        #expect(WalkOwnerPolicy.applyPeerOwner(current: .phone, declared: .watch) == .watch)
        #expect(WalkOwnerPolicy.startFromPeer(device: .watch, declaredOwner: .phone, reachability: none) == .watch)
        let claimed = WalkOwnerPolicy.watchClaim(lastKnownSteps: 40)
        #expect(claimed.owner == .watch)
        #expect(claimed.carriedSteps == 40)
        let seeded = BreakWalkMerge.baseline(carried: claimed.carriedSteps, remoteLiveSteps: 12, stepTarget: 150)
        #expect(seeded.baseline == 40)
    }

    @Test func phoneDeclarationDoesNotStealFromWatch() {
        #expect(WalkOwnerPolicy.applyPeerOwner(current: .watch, declared: .phone) == .watch)
    }

    @Test func installedWatchSilenceDoesNotHandPhone() {
        #expect(
            WalkOwnerPolicy.considerHandover(
                current: .watch,
                watchCanOwn: true,
                watchHasSignaled: true,
                silentFor: 30,
                macLocked: true,
                lastKnownSteps: 40
            ) == nil
        )
    }

    @Test func installedWatchThatNeverClaimsHandsPhone() {
        #expect(
            WalkOwnerPolicy.considerHandover(
                current: .watch,
                watchCanOwn: true,
                watchHasSignaled: false,
                silentFor: 9,
                macLocked: true,
                lastKnownSteps: 0
            ) == nil
        )
        let taken = WalkOwnerPolicy.considerHandover(
            current: .watch,
            watchCanOwn: true,
            watchHasSignaled: false,
            silentFor: 10,
            macLocked: true,
            lastKnownSteps: 12
        )
        #expect(taken?.owner == .phone)
        #expect(taken?.carriedSteps == 12)
    }

    @Test func watchUninstalledSilenceHandsPhoneCarriedSteps() {
        #expect(
            WalkOwnerPolicy.considerHandover(
                current: .watch,
                watchCanOwn: false,
                silentFor: 9,
                macLocked: true,
                lastKnownSteps: 40
            ) == nil
        )
        let taken = WalkOwnerPolicy.considerHandover(
            current: .watch,
            watchCanOwn: false,
            silentFor: 10,
            macLocked: true,
            lastKnownSteps: 40
        )
        #expect(taken?.owner == .phone)
        #expect(taken?.carriedSteps == 40)
    }

    @Test func phoneSilentLetsWatchTakeOver() {
        #expect(
            WalkOwnerPolicy.considerWatchTakeover(
                current: .phone,
                silentFor: 9,
                macLocked: true,
                lastKnownSteps: 55
            ) == nil
        )
        let taken = WalkOwnerPolicy.considerWatchTakeover(
            current: .phone,
            silentFor: 10,
            macLocked: true,
            lastKnownSteps: 55
        )
        #expect(taken?.owner == .watch)
        #expect(taken?.carriedSteps == 55)
        #expect(
            WalkOwnerPolicy.considerWatchTakeover(
                current: .watch,
                silentFor: 30,
                macLocked: true,
                lastKnownSteps: 55
            ) == nil
        )
        #expect(
            WalkOwnerPolicy.considerWatchTakeover(
                current: .phone,
                silentFor: 10,
                macLocked: false,
                lastKnownSteps: 55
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

    @Test func freshWatchStartWithoutPeerStillOwns() {
        #expect(
            WalkOwnerPolicy.startFromPeer(device: .watch, declaredOwner: nil, reachability: none) == .watch
        )
    }

    @Test func handoverRunsEvenAfterStepTargetIsMet() {
        let taken = WalkOwnerPolicy.considerHandover(
            current: .watch,
            watchCanOwn: false,
            silentFor: 10,
            macLocked: true,
            lastKnownSteps: 150
        )
        #expect(taken?.owner == .phone)
        #expect(taken?.carriedSteps == 150)
        #expect(
            WalkOwnerPolicy.considerHandover(
                current: .watch,
                silentFor: 10,
                macLocked: false,
                lastKnownSteps: 150
            ) == nil
        )
    }
}
