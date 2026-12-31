import SitBreakCore

extension BreakSessionModel {
    func finishAndSleep() {
        stopMotionAndTimers()
        backgroundHold.end()
        ble.sleep()
        phase = .idle
        steps = 0
        carriedSteps = 0
        stepBaseline = 0
        aptDeadline = nil
        sawMacBreak = false
        PhoneLiveActivity.sync(.end)
    }

    func showComplete() {
        let already = phase == .complete
        phase = .complete
        stopMotionAndTimers()
        backgroundHold.end()
        playSuccessHapticOnce()
        guard !already else { return }
        notifier.clear()
        companion?.pingEndBreak()
        refreshLiveActivity()
    }

    func abandonWalk() {
        stopMotionAndTimers()
        backgroundHold.end()
        phase = .idle
        steps = 0
        carriedSteps = 0
        stepBaseline = 0
        aptSecondsRemaining = 0
        aptDeadline = nil
        sawMacBreak = false
        notifier.clear()
        companion?.pingEndBreak()
        refreshLiveActivity()
    }

    func playSuccessHapticOnce() {
        guard !hapticPlayed else { return }
        hapticPlayed = true
        successHapticTick += 1
    }

    func stopMotionAndTimers() {
        stepTask?.cancel()
        stepTask = nil
        stepPoll?.cancel()
        stepPoll = nil
        stepCounter.stop()
        stopTimers()
    }
}
