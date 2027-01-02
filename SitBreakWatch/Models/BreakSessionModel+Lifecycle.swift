import SitBreakCore

extension BreakSessionModel {
    func keepRuntimeAlive() {
        guard isCountingWalk else { return }
        guard phase == .walking || phase == .aptReset || phase == .sending else { return }
        runtime.onExpired = { [weak self] in
            self?.keepRuntimeAlive()
        }
        guard !runtime.isRunning else { return }
        runtime.startFromUserAction()
    }

    func retryUnlock() {
        guard walkDecision.shouldSendUnlock(on: .watch) else { return }
        walkDecision = walkDecision.notingUnlockSent()
        ble.sendUnlock(steps: steps, aptResetCompleted: aptResetCompleted)
        phase = .sending
    }

    func finishAndSleep() {
        stopMotionAndTimers()
        runtime.onExpired = nil
        runtime.invalidate()
        ble.sleep()
        phase = .idle
        steps = 0
        carriedSteps = 0
        stepBaseline = 0
        aptDeadline = nil
        sawMacBreak = false
        walkDecision = WalkOwnerDecision(owner: .watch)
        lastPeerOwner = nil
    }

    func abandonWalk() {
        stopMotionAndTimers()
        runtime.onExpired = nil
        runtime.invalidate()
        phase = .idle
        steps = 0
        carriedSteps = 0
        stepBaseline = 0
        aptSecondsRemaining = 0
        aptDeadline = nil
        sawMacBreak = false
        walkDecision = WalkOwnerDecision(owner: .watch)
        lastPeerOwner = nil
        notifier.clear()
        companion?.pingCancelBreak()
    }

    func stopTimers() {
        aptTask?.cancel()
        aptTask = nil
        cueTask?.cancel()
        cueTask = nil
        aptSecondsRemaining = 0
    }

    func stopMotionAndTimers() {
        handoverTask?.cancel()
        handoverTask = nil
        stepTask?.cancel()
        stepTask = nil
        stepPoll?.cancel()
        stepPoll = nil
        stepCounter.stop()
        stopTimers()
    }
}
