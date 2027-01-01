import Testing
@testable import SitBreakCore

@Suite("Watch primary action")
struct WatchPrimaryActionTests {
    @Test func idleStartsWalkWhenABreakCanBegin() {
        #expect(
            WatchPrimaryActionPolicy.resolve(
                phase: .idle,
                canStartBreak: true,
                microphoneInUse: false,
                postureAwaitingStart: false
            ) == .startWalk
        )
    }

    @Test func idleHasNoPrimaryWhenBluetoothBlocksANewBreak() {
        #expect(
            WatchPrimaryActionPolicy.resolve(
                phase: .idle,
                canStartBreak: false,
                microphoneInUse: false,
                postureAwaitingStart: false
            ) == nil
        )
    }

    @Test func idleHasNoPrimaryWhileTheMicrophoneHoldIsOn() {
        #expect(
            WatchPrimaryActionPolicy.resolve(
                phase: .idle,
                canStartBreak: true,
                microphoneInUse: true,
                postureAwaitingStart: false
            ) == nil
        )
    }

    @Test func walkingHasNoPrimaryBecauseTheWalkAlreadyStarted() {
        #expect(
            WatchPrimaryActionPolicy.resolve(
                phase: .walking,
                canStartBreak: true,
                microphoneInUse: false,
                postureAwaitingStart: false
            ) == nil
        )
    }

    @Test func postureStartIsPrimaryOnlyWhileTheTimerHasNotStarted() {
        #expect(
            WatchPrimaryActionPolicy.resolve(
                phase: .aptReset,
                canStartBreak: true,
                microphoneInUse: false,
                postureAwaitingStart: true
            ) == .startPosture
        )
        #expect(
            WatchPrimaryActionPolicy.resolve(
                phase: .aptReset,
                canStartBreak: true,
                microphoneInUse: false,
                postureAwaitingStart: false
            ) == nil
        )
    }

    @Test func sendingAndCompleteNeverGetAPrimaryAction() {
        for phase: CompanionBreakPhase in [.sending, .complete] {
            #expect(
                WatchPrimaryActionPolicy.resolve(
                    phase: phase,
                    canStartBreak: true,
                    microphoneInUse: false,
                    postureAwaitingStart: false
                ) == nil
            )
        }
    }

    @Test func onlyStartBreakAndStartPostureArePrimary() {
        #expect(WatchPrimaryActionPolicy.isPrimary(.startBreak, for: .startWalk))
        #expect(WatchPrimaryActionPolicy.isPrimary(.startPosture, for: .startPosture))
        #expect(!WatchPrimaryActionPolicy.isPrimary(.startBreak, for: .startPosture))
        #expect(!WatchPrimaryActionPolicy.isPrimary(.startPosture, for: .startWalk))
        #expect(!WatchPrimaryActionPolicy.isPrimary(.skipPosture, for: .startPosture))
        #expect(!WatchPrimaryActionPolicy.isPrimary(.skipPosture, for: .startWalk))
        #expect(!WatchPrimaryActionPolicy.isPrimary(.retryUnlock, for: .startWalk))
        #expect(!WatchPrimaryActionPolicy.isPrimary(.done, for: .startWalk))
        #expect(!WatchPrimaryActionPolicy.isPrimary(.skipPosture, for: nil))
    }
}
