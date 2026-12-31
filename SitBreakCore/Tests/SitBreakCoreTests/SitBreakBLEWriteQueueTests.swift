import XCTest
@testable import SitBreakCore

final class SitBreakBLEWriteQueueTests: XCTestCase {
    func testNewerConfigSurvivesOlderWriteSuccess() {
        var queue = SitBreakBLEWriteQueue()
        let first = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 100, aptResetEnabled: true, sitDurationMinutes: 30, holdForMicrophone: true)
        )
        let second = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 200, aptResetEnabled: false, sitDurationMinutes: 45, holdForMicrophone: false)
        )
        queue.pendingConfig = first
        XCTAssertEqual(queue.beginNext()?.payload, first)
        queue.pendingConfig = second
        XCTAssertEqual(queue.finish(failed: false), .succeeded(.config))
        XCTAssertEqual(queue.pendingConfig, second)
        XCTAssertFalse(queue.isWriting)
        XCTAssertEqual(queue.beginNext()?.payload, second)
    }

    func testNewerStepsSurviveOlderWriteSuccess() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(10)
        XCTAssertNotNil(queue.beginNext())
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(40)
        XCTAssertEqual(queue.finish(failed: false), .succeeded(.steps))
        XCTAssertEqual(queue.pendingSteps, SitBreakBLEProtocol.encodeSteps(40))
    }

    func testNewerUnlockSurvivesOlderWriteSuccess() {
        var queue = SitBreakBLEWriteQueue()
        let first = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 10, aptResetCompleted: false))
        let second = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 80, aptResetCompleted: true))
        queue.pendingUnlock = first
        XCTAssertNotNil(queue.beginNext())
        queue.pendingUnlock = second
        XCTAssertEqual(queue.finish(failed: false), .unlockSucceeded)
        XCTAssertEqual(queue.pendingUnlock, second)
    }

    func testSecondWriteWaitsUntilInFlightClears() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingConfig = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 150, aptResetEnabled: true)
        )
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(1)
        XCTAssertEqual(queue.beginNext()?.command, .steps)
        XCTAssertNil(queue.beginNext())
        queue.abandonInFlight()
        XCTAssertNil(queue.beginNext())
        queue.noteLinkReset()
        XCTAssertEqual(queue.beginNext()?.command, .steps)
    }

    func testAbandonInFlightKeepsPendingForRetry() {
        var queue = SitBreakBLEWriteQueue()
        let config = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 150, aptResetEnabled: true, sitDurationMinutes: 30, holdForMicrophone: true)
        )
        queue.pendingConfig = config
        XCTAssertNotNil(queue.beginNext())
        queue.abandonInFlight()
        XCTAssertTrue(queue.isWriting)
        XCTAssertEqual(queue.pendingConfig, config)
        XCTAssertNil(queue.beginNext())
        queue.noteLinkReset()
        XCTAssertFalse(queue.isWriting)
        XCTAssertEqual(queue.beginNext()?.payload, config)
    }

    func testLateFinishAfterAbandonIsIdle() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingUnlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 1, aptResetCompleted: false))
        XCTAssertNotNil(queue.beginNext())
        queue.abandonInFlight()
        XCTAssertEqual(queue.finish(failed: false), .idle)
        XCTAssertNotNil(queue.pendingUnlock)
    }

    func testLateFinishCannotCompleteWriteStartedAfterAbandon() {
        var queue = SitBreakBLEWriteQueue()
        let first = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 100, aptResetEnabled: true)
        )
        let second = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 200, aptResetEnabled: false)
        )
        queue.pendingConfig = first
        XCTAssertNotNil(queue.beginNext())
        queue.abandonInFlight()
        queue.pendingConfig = second
        XCTAssertNil(queue.beginNext())
        queue.inFlight = .config
        queue.inFlightPayload = second
        XCTAssertEqual(queue.finish(failed: false), .idle)
        XCTAssertEqual(queue.pendingConfig, second)
        queue.noteLinkReset()
        XCTAssertEqual(queue.beginNext()?.payload, second)
        XCTAssertEqual(queue.finish(failed: false), .succeeded(.config))
        XCTAssertNil(queue.pendingConfig)
    }

    func testFailedConfigRetriesWithoutClearing() {
        var queue = SitBreakBLEWriteQueue()
        let config = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 120, aptResetEnabled: false)
        )
        queue.pendingConfig = config
        XCTAssertNotNil(queue.beginNext())
        XCTAssertEqual(queue.finish(failed: true), .retry)
        XCTAssertEqual(queue.pendingConfig, config)
    }

    func testPriorityIsUnlockThenEndThenStartThenStepsThenConfig() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingConfig = SitBreakBLEProtocol.encodeConfig(.init(stepTarget: 1, aptResetEnabled: true))
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(2)
        queue.pendingStart = SitBreakBLEProtocol.encodeStart(.init())
        queue.pendingEnd = SitBreakBLEProtocol.encodeEnd()
        queue.pendingUnlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 3, aptResetCompleted: false))
        XCTAssertEqual(queue.beginNext()?.command, .unlock)
        _ = queue.finish(failed: false)
        XCTAssertEqual(queue.beginNext()?.command, .end)
        _ = queue.finish(failed: false)
        XCTAssertEqual(queue.beginNext()?.command, .start)
        _ = queue.finish(failed: false)
        XCTAssertEqual(queue.beginNext()?.command, .steps)
        _ = queue.finish(failed: false)
        XCTAssertEqual(queue.beginNext()?.command, .config)
    }

    func testConnectingScanTimeoutGivesUp() {
        XCTAssertEqual(
            SitBreakBLEScanTimeout.decide(
                isConnected: false,
                isUnlocked: false,
                peekOnly: false,
                keepAliveEnabled: true
            ),
            .giveUp
        )
    }

    func testConnectedScanTimeoutKeepsLink() {
        XCTAssertEqual(
            SitBreakBLEScanTimeout.decide(
                isConnected: true,
                isUnlocked: false,
                peekOnly: false,
                keepAliveEnabled: true
            ),
            .keepLink
        )
    }

    func testPeekConnectedScanTimeoutSleeps() {
        XCTAssertEqual(
            SitBreakBLEScanTimeout.decide(
                isConnected: true,
                isUnlocked: false,
                peekOnly: true,
                keepAliveEnabled: false
            ),
            .sleepAfterPeek
        )
    }

    func testUnlockedScanTimeoutKeepsLink() {
        XCTAssertEqual(
            SitBreakBLEScanTimeout.decide(
                isConnected: false,
                isUnlocked: true,
                peekOnly: false,
                keepAliveEnabled: false
            ),
            .keepLink
        )
    }
}
