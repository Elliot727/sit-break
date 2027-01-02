import Foundation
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
        let firstWrite = queue.beginNext()
        #expect(firstWrite?.payload == first)
        queue.pendingConfig = second
        let firstFinish = queue.finish(failed: false)
        #expect(firstFinish == .succeeded(.config))
        #expect(queue.pendingConfig == second)
        #expect(!queue.isWriting)
        let secondWrite = queue.beginNext()
        #expect(secondWrite?.payload == second)
    }

    @Test func newerStepsSurviveOlderWriteSuccess() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(10)
        let firstWrite = queue.beginNext()
        #expect(firstWrite != nil)
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(40)
        let firstFinish = queue.finish(failed: false)
        #expect(firstFinish == .succeeded(.steps))
        #expect(queue.pendingSteps == SitBreakBLEProtocol.encodeSteps(40))
    }

    @Test func newerUnlockSurvivesOlderWriteSuccess() {
        var queue = SitBreakBLEWriteQueue()
        let first = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 10, aptResetCompleted: false))
        let second = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 80, aptResetCompleted: true))
        queue.pendingUnlock = first
        let firstWrite = queue.beginNext()
        #expect(firstWrite != nil)
        queue.pendingUnlock = second
        let firstFinish = queue.finish(failed: false)
        #expect(firstFinish == .unlockSucceeded)
        #expect(queue.pendingUnlock == second)
    }

    @Test func secondWriteWaitsUntilInFlightClears() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingConfig = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 150, aptResetEnabled: true)
        )
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(1)
        let first = queue.beginNext()
        #expect(first?.command == .steps)
        let whileInFlight = queue.beginNext()
        #expect(whileInFlight == nil)
        queue.abandonInFlight()
        let afterAbandon = queue.beginNext()
        #expect(afterAbandon == nil)
        queue.noteLinkReset()
        let afterReset = queue.beginNext()
        #expect(afterReset?.command == .steps)
    }

    @Test func unlockSurvivesDisconnectThenSendsOnce() {
        var queue = SitBreakBLEWriteQueue()
        let payload = SitBreakBLEProtocol.encodeUnlock(
            .unlock(steps: 150, aptResetCompleted: true, breakID: 9)
        )
        queue.pendingUnlock = payload
        #expect(queue.beginNext()?.command == .unlock)
        queue.abandonInFlight()
        queue.noteLinkReset()
        let retry = queue.beginNext()
        #expect(retry?.command == .unlock)
        #expect(retry?.payload == payload)
        #expect(queue.finish(failed: false) == .unlockSucceeded)
        #expect(queue.pendingUnlock == nil)
        #expect(queue.beginNext() == nil)
    }

    @Test func abandonInFlightKeepsPendingForRetry() {
        var queue = SitBreakBLEWriteQueue()
        let config = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 150, aptResetEnabled: true, sitDurationMinutes: 30, holdForMicrophone: true)
        )
        queue.pendingConfig = config
        let firstWrite = queue.beginNext()
        #expect(firstWrite != nil)
        queue.abandonInFlight()
        #expect(queue.isWriting)
        #expect(queue.pendingConfig == config)
        let whileAbandoned = queue.beginNext()
        #expect(whileAbandoned == nil)
        queue.noteLinkReset()
        #expect(!queue.isWriting)
        let retry = queue.beginNext()
        #expect(retry?.payload == config)
    }

    @Test func lateFinishAfterAbandonIsIdle() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingUnlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 1, aptResetCompleted: false))
        let firstWrite = queue.beginNext()
        #expect(firstWrite != nil)
        queue.abandonInFlight()
        let lateFinish = queue.finish(failed: false)
        #expect(lateFinish == .idle)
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
        let firstWrite = queue.beginNext()
        #expect(firstWrite != nil)
        queue.abandonInFlight()
        queue.pendingConfig = second
        let blocked = queue.beginNext()
        #expect(blocked == nil)
        queue.inFlight = .config
        queue.inFlightPayload = second
        let lateFinish = queue.finish(failed: false)
        #expect(lateFinish == .idle)
        #expect(queue.pendingConfig == second)
        queue.noteLinkReset()
        let retry = queue.beginNext()
        #expect(retry?.payload == second)
        let retryFinish = queue.finish(failed: false)
        #expect(retryFinish == .succeeded(.config))
        #expect(queue.pendingConfig == nil)
    }

    @Test func failedConfigRetriesWithoutClearing() {
        var queue = SitBreakBLEWriteQueue()
        let config = SitBreakBLEProtocol.encodeConfig(
            .init(stepTarget: 120, aptResetEnabled: false)
        )
        queue.pendingConfig = config
        let firstWrite = queue.beginNext()
        #expect(firstWrite != nil)
        let failed = queue.finish(failed: true)
        #expect(failed == .retry)
        #expect(queue.pendingConfig == config)
    }

    @Test func priorityIsUnlockThenEndThenStartThenStepsThenConfig() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingConfig = SitBreakBLEProtocol.encodeConfig(.init(stepTarget: 1, aptResetEnabled: true))
        queue.pendingSteps = SitBreakBLEProtocol.encodeSteps(2)
        queue.pendingStart = SitBreakBLEProtocol.encodeStart(.init())
        queue.pendingEnd = SitBreakBLEProtocol.encodeEnd()
        queue.pendingUnlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 3, aptResetCompleted: false))
        let unlock = queue.beginNext()
        #expect(unlock?.command == .unlock)
        _ = queue.finish(failed: false)
        let end = queue.beginNext()
        #expect(end?.command == .end)
        _ = queue.finish(failed: false)
        let start = queue.beginNext()
        #expect(start?.command == .start)
        _ = queue.finish(failed: false)
        let steps = queue.beginNext()
        #expect(steps?.command == .steps)
        _ = queue.finish(failed: false)
        let config = queue.beginNext()
        #expect(config?.command == .config)
    }

    @Test func clearAllDropsPendingAndInFlight() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingUnlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 1, aptResetCompleted: false))
        queue.pendingStart = SitBreakBLEProtocol.encodeStart(.init())
        #expect(queue.hasPending)
        let started = queue.beginNext()
        #expect(started != nil)
        queue.clearAll()
        #expect(!queue.hasPending)
        #expect(!queue.isWriting)
        let afterClear = queue.beginNext()
        #expect(afterClear == nil)
        let idleFinish = queue.finish(failed: false)
        #expect(idleFinish == .idle)
    }

    @Test func startRetriesThreeTimesThenDrops() {
        var queue = SitBreakBLEWriteQueue()
        queue.pendingStart = SitBreakBLEProtocol.encodeStart(.init())
        let first = queue.beginNext()
        #expect(first?.command == .start)
        let firstFail = queue.finish(failed: true)
        #expect(firstFail == .retry)
        #expect(queue.pendingStart != nil)
        let second = queue.beginNext()
        #expect(second != nil)
        let secondFail = queue.finish(failed: true)
        #expect(secondFail == .retry)
        let third = queue.beginNext()
        #expect(third != nil)
        let thirdFail = queue.finish(failed: true)
        #expect(thirdFail == .retry)
        #expect(queue.pendingStart == nil)
        #expect(queue.startAttempts == 0)
    }

    @Test func failedUnlockDoesNotClearPending() {
        var queue = SitBreakBLEWriteQueue()
        let unlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 9, aptResetCompleted: false))
        queue.pendingUnlock = unlock
        let write = queue.beginNext()
        #expect(write != nil)
        let failed = queue.finish(failed: true)
        #expect(failed == .unlockFailed)
        #expect(queue.pendingUnlock == unlock)
        #expect(SitBreakBLEWriteQueue.writeResponseTimeout == 5)
    }

    @Test func failedStepsClearsOnlyTheSentPayload() {
        var queue = SitBreakBLEWriteQueue()
        let first = SitBreakBLEProtocol.encodeSteps(4)
        let second = SitBreakBLEProtocol.encodeSteps(9)
        queue.pendingSteps = first
        let write = queue.beginNext()
        #expect(write != nil)
        queue.pendingSteps = second
        let failed = queue.finish(failed: true)
        #expect(failed == .retry)
        #expect(queue.pendingSteps == second)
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
