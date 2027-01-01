import XCTest
@testable import SitBreakCore

final class WatchPrimaryActionTests: XCTestCase {
    func testIdleStartsWalkWhenABreakCanBegin() {
        XCTAssertEqual(
            WatchPrimaryActionPolicy.resolve(
                phase: .idle,
                canStartBreak: true,
                microphoneInUse: false,
                postureAwaitingStart: false
            ),
            .startWalk
        )
    }

    func testIdleHasNoPrimaryWhenBluetoothBlocksANewBreak() {
        XCTAssertNil(
            WatchPrimaryActionPolicy.resolve(
                phase: .idle,
                canStartBreak: false,
                microphoneInUse: false,
                postureAwaitingStart: false
            )
        )
    }

    func testIdleHasNoPrimaryWhileTheMicrophoneHoldIsOn() {
        XCTAssertNil(
            WatchPrimaryActionPolicy.resolve(
                phase: .idle,
                canStartBreak: true,
                microphoneInUse: true,
                postureAwaitingStart: false
            )
        )
    }

    func testWalkingHasNoPrimaryBecauseTheWalkAlreadyStarted() {
        XCTAssertNil(
            WatchPrimaryActionPolicy.resolve(
                phase: .walking,
                canStartBreak: true,
                microphoneInUse: false,
                postureAwaitingStart: false
            )
        )
    }

    func testPostureStartIsPrimaryOnlyWhileTheTimerHasNotStarted() {
        XCTAssertEqual(
            WatchPrimaryActionPolicy.resolve(
                phase: .aptReset,
                canStartBreak: true,
                microphoneInUse: false,
                postureAwaitingStart: true
            ),
            .startPosture
        )
        XCTAssertNil(
            WatchPrimaryActionPolicy.resolve(
                phase: .aptReset,
                canStartBreak: true,
                microphoneInUse: false,
                postureAwaitingStart: false
            )
        )
    }

    func testSendingAndCompleteNeverGetAPrimaryAction() {
        for phase: CompanionBreakPhase in [.sending, .complete] {
            XCTAssertNil(
                WatchPrimaryActionPolicy.resolve(
                    phase: phase,
                    canStartBreak: true,
                    microphoneInUse: false,
                    postureAwaitingStart: false
                )
            )
        }
    }

    func testOnlyStartBreakAndStartPostureArePrimary() {
        XCTAssertTrue(WatchPrimaryActionPolicy.isPrimary(.startBreak, for: .startWalk))
        XCTAssertTrue(WatchPrimaryActionPolicy.isPrimary(.startPosture, for: .startPosture))
        XCTAssertFalse(WatchPrimaryActionPolicy.isPrimary(.startBreak, for: .startPosture))
        XCTAssertFalse(WatchPrimaryActionPolicy.isPrimary(.startPosture, for: .startWalk))
        XCTAssertFalse(WatchPrimaryActionPolicy.isPrimary(.skipPosture, for: .startPosture))
        XCTAssertFalse(WatchPrimaryActionPolicy.isPrimary(.skipPosture, for: .startWalk))
        XCTAssertFalse(WatchPrimaryActionPolicy.isPrimary(.retryUnlock, for: .startWalk))
        XCTAssertFalse(WatchPrimaryActionPolicy.isPrimary(.done, for: .startWalk))
        XCTAssertFalse(WatchPrimaryActionPolicy.isPrimary(.skipPosture, for: nil))
    }
}
