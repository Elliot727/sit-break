import SitBreakCore

extension BreakSessionModel {
    func finishAndSleep() {
        stopMotionAndTimers()
        walkDecision = WalkOwnerDecision(owner: .phone)
        lastWatchProgressAt = nil
        watchHasSignaledThisBreak = false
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
        walkDecision = WalkOwnerDecision(owner: .phone)
        lastWatchProgressAt = nil
        watchHasSignaledThisBreak = false
        notifier.clear()
        companion?.pingCancelBreak()
        refreshLiveActivity()
    }

    func playSuccessHapticOnce() {
        guard !hapticPlayed else { return }
        hapticPlayed = true
        successHapticTick += 1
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
