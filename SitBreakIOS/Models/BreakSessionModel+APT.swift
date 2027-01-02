import Foundation
import SitBreakCore

extension BreakSessionModel {
    /// Leaves the posture timer and unlocks. This does not end the break early.
    func skipPosture() {
        guard phase == .aptReset else { return }
        aptResetCompleted = false
        finishResetAndUnlock()
    }

    func beginAPT() {
        guard isCountingWalk else { return }
        phase = .aptReset
        aptDeadline = Date().addingTimeInterval(settings.aptResetDuration)
        aptSecondsRemaining = max(1, Int(settings.aptResetDuration.rounded()))
        backgroundHold.begin(named: "sitbreak.posture") { [weak self] in
            guard let self else { return }
            self.tickAPT()
            self.backgroundHold.end()
        }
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
        refreshLiveActivity()
    }

    func tickAPT() {
        guard phase == .aptReset, let aptDeadline else { return }
        let left = aptDeadline.timeIntervalSinceNow
        if left <= 0 {
            aptResetCompleted = true
            finishResetAndUnlock()
            return
        }
        aptSecondsRemaining = max(1, Int(left.rounded()))
    }

    func finishResetAndUnlock() {
        stopTimers()
        guard walkDecision.shouldSendUnlock(on: .phone) else {
            refreshLiveActivity()
            return
        }
        walkDecision = walkDecision.notingUnlockSent()
        phase = .sending
        ble.sendUnlock(steps: max(steps, settings.stepTarget), aptResetCompleted: aptResetCompleted)
        refreshLiveActivity()
    }

    func stopTimers() {
        aptTask?.cancel()
        aptTask = nil
        cueTask?.cancel()
        cueTask = nil
        aptSecondsRemaining = 0
    }
}
