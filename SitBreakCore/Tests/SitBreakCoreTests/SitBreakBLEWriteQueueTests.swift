import Testing
@testable import SitBreakCore

@Suite
struct SitBreakBLEWriteQueueTests {
    @Test func newerConfigSurvivesOlderWriteSuccess() {
        var queue = SitBreakBLEWriteQueue()
        let first = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 100, aptResetEnabled: true, sitDurationMinutes: 30, holdForMicrophone: true)
        )
        let second = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 200, aptResetEnabled: false, sitDurationMinutes: 45, holdForMicrophone: false)
        )
        queue.pendingConfig = first
        #expect(queue.beginNext()?.payload == first)
        queue.pendingConfig = second
        #expect(queue.finish(failed: false) == .succeeded(.config))
        #expect(queue.pendingConfig == second)
        #expect(!queue.isWriting)
        #expect(queue.beginNext()?.payload == second)
    }

    @Test func newerStepsSurviveOlderWriteSuccess() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(10)
        #expect(queue.beginNext() != nil)
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(40)
        #expect(queue.finish(failed: false) == .succeeded(.steps))
        #expect(queue.pendingSteps == SitBreakBLEProtocol.encodeSteps(40))
    }

    @Test func newerUnlockSurvivesOlderWriteSuccess() {
        var queue = SitBreakBLEWriteQueue()
        let first = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 10, aptResetCompleted: false))
        let second = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 80, aptResetCompleted: true))
        queue.pendingUnlock = first
        #expect(queue.beginNext() != nil)
        queue.pendingUnlock = second
        #expect(queue.finish(failed: false) == .unlockSucceeded)
        #expect(queue.pendingUnlock == second)
    }

    @Test func secondWriteWaitsUntilInFlightClears() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingConfig = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 150, aptResetEnabled: true)
        )
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(1)
        #expect(queue.beginNext()?.command == .steps)
        #expect(queue.beginNext() == nil)
        queue.abandonInFlight()
        #expect(queue.beginNext() == nil)
        queue.noteLinkReset()
        #expect(queue.beginNext()?.command == .steps)
    }

    @Test func abandonInFlightKeepsPendingForRetry() {
        var queue = SitBreakBLEWriteQueue()
        let config = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 150, aptResetEnabled: true, sitDurationMinutes: 30, holdForMicrophone: true)
        )
        queue.pendingConfig = config
        #expect(queue.beginNext() != nil)
        queue.abandonInFlight()
        #expect(queue.isWriting)
        #expect(queue.pendingConfig == config)
        #expect(queue.beginNext() == nil)
        queue.noteLinkReset()
        #expect(!queue.isWriting)
        #expect(queue.beginNext()?.payload == config)
    }

    @Test func lateFinishAfterAbandonIsIdle() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingUnlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 1, aptResetCompleted: false))
        #expect(queue.beginNext() != nil)
        queue.abandonInFlight()
        #expect(queue.finish(failed: false) == .idle)
        #expect(queue.pendingUnlock != nil)
    }

    @Test func lateFinishCannotCompleteWriteStartedAfterAbandon() {
        var queue = SitBreakBLEWriteQueue()
        let first = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 100, aptResetEnabled: true)
        )
        let second = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 200, aptResetEnabled: false)
        )
        queue.pendingConfig = first
        #expect(queue.beginNext() != nil)
        queue.abandonInFlight()
        queue.pendingConfig = second
        #expect(queue.beginNext() == nil)
        queue.inFlight = .config
        queue.inFlightPayload = second
        #expect(queue.finish(failed: false) == .idle)
        #expect(queue.pendingConfig == second)
        queue.noteLinkReset()
        #expect(queue.beginNext()?.payload == second)
        #expect(queue.finish(failed: false) == .succeeded(.config))
        #expect(queue.pendingConfig == nil)
    }

    @Test func failedConfigRetriesWithoutClearing() {
        var queue = SitBreakBLEWriteQueue()
        let config = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 120, aptResetEnabled: false)
        )
        queue.pendingConfig = config
        #expect(queue.beginNext() != nil)
        #expect(queue.finish(failed: true) == .retry)
        #expect(queue.pendingConfig == config)
    }

    @Test func priorityIsUnlockThenEndThenStartThenStepsThenConfig() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingConfig = SitBreakBLEProtocol.encodeConfig(.init(stepTarget: 1, aptResetEnabled: true))
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(2)
        queue.pendingStart = SitBreakBLEProtocol.encodeStart(.init())
        queue.pendingEnd = SitBreakBLEProtocol.encodeEnd()
        queue.pendingUnlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 3, aptResetCompleted: false))
        #expect(queue.beginNext()?.command == .unlock)
        _ = queue.finish(failed: false)
        #expect(queue.beginNext()?.command == .end)
        _ = queue.finish(failed: false)
        #expect(queue.beginNext()?.command == .start)
        _ = queue.finish(failed: false)
        #expect(queue.beginNext()?.command == .steps)
        _ = queue.finish(failed: false)
        #expect(queue.beginNext()?.command == .config)
    }

    @Test(arguments: [
        ScanTimeoutCase(isConnected: false, isUnlocked: false, peekOnly: false, keepAliveEnabled: true, expected: .giveUp),
        ScanTimeoutCase(isConnected: true, isUnlocked: false, peekOnly: false, keepAliveEnabled: true, expected: .keepLink),
        ScanTimeoutCase(isConnected: true, isUnlocked: false, peekOnly: true, keepAliveEnabled: false, expected: .sleepAfterPeek),
        ScanTimeoutCase(isConnected: false, isUnlocked: true, peekOnly: false, keepAliveEnabled: false, expected: .keepLink),
    ])
    func scanTimeout(_ sample: ScanTimeoutCase) {
        #expect(
            SitBreakBLEScanTimeout.decide(
                isConnected: sample.isConnected,
                isUnlocked: sample.isUnlocked,
                peekOnly: sample.peekOnly,
                keepAliveEnabled: sample.keepAliveEnabled
            ) == sample.expected
        )
    }
}

struct ScanTimeoutCase: Sendable {
    var isConnected: Bool
    var isUnlocked: Bool
    var peekOnly: Bool
    var keepAliveEnabled: Bool
    var expected: SitBreakBLEScanTimeout.Decision
}
