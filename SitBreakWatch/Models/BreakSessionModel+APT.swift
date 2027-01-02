import Foundation
import SitBreakCore

extension BreakSessionModel {
    /// Leaves the posture timer and unlocks. This does not end the break early.
    func skipPosture() {
        guard phase == .aptReset else { return }
        aptResetCompleted = false
        finishResetAndUnlock()
    }

    /// Shows the posture screen at 30s without starting the clock (watchOS 11 Double Tap / Start).
    func prepareAPT() {
        guard isCountingWalk else { return }
        guard phase == .walking else { return }
        phase = .aptReset
        aptDeadline = nil
        aptSecondsRemaining = max(1, Int(settings.aptResetDuration.rounded()))
        cueIndex = 0
    }

    func beginAPT() {
        guard isCountingWalk else { return }
        guard phase == .walking || phase == .aptReset else { return }
        guard aptDeadline == nil else { return }
        phase = .aptReset
        let clock = APTResetClock.start(duration: settings.aptResetDuration)
        aptDeadline = clock.deadline
        aptSecondsRemaining = clock.remaining
        cueIndex = 0
        aptTask?.cancel()
        cueTask?.cancel()
        aptTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled, self.phase == .aptReset {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                self.tickAPT()
            }
        }
        cueTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled, self.phase == .aptReset {
                try? await Task.sleep(for: .seconds(6))
                guard !Task.isCancelled, self.phase == .aptReset else { return }
                self.cueIndex += 1
            }
        }
    }

    func tickAPT() {
        guard phase == .aptReset, let aptDeadline else { return }
        guard let remaining = APTResetClock.remaining(deadline: aptDeadline) else {
            aptResetCompleted = true
            finishResetAndUnlock()
            return
        }
        aptSecondsRemaining = remaining
    }

    func finishResetAndUnlock() {
        stopTimers()
        guard walkDecision.shouldSendUnlock(on: .watch) else { return }
        walkDecision = walkDecision.notingUnlockSent()
        phase = .sending
        ble.sendUnlock(steps: max(steps, settings.stepTarget), aptResetCompleted: aptResetCompleted)
    }
}
