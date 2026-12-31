import Foundation
import SitBreakCore

extension BreakSessionModel {
    func startBreak(fromRemote: Bool = false, relayToMac: Bool = false) {
        let tellMac = !fromRemote || relayToMac
        if phase == .complete {
            // The done screen stays until a new break actually starts. A leftover
            // notification tap must not lock the Mac again.
            guard fromRemote else { return }
        } else if phase != .idle {
            if tellMac, phase == .walking { ble.sendStartBreak() }
            return
        }
        guard canStartBreak else { return }
        hapticPlayed = false
        aptResetCompleted = false
        let carried = max(carriedSteps, ble.remoteLiveSteps)
        steps = 0
        carriedSteps = 0
        stepBaseline = min(settings.stepTarget, max(0, carried))
        stepOrigin = Date()
        phase = .walking
        ble.prepareForBreak()
        if tellMac { ble.sendStartBreak() }
        if !fromRemote { companion?.pingStartBreak() }
        if stepBaseline > 0 { applyTotal(stepBaseline, broadcast: false) }
        let origin = stepOrigin
        stepTask?.cancel()
        stepPoll?.cancel()
        stepTask = Task { @MainActor [weak self] in
            guard let self else { return }
            for await liveSteps in self.stepCounter.updates(from: origin) {
                self.handleSteps(liveSteps)
            }
        }
        stepPoll = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled, self.phase == .walking {
                let count = await self.stepCounter.cumulativeSteps(since: origin)
                guard !Task.isCancelled else { return }
                self.handleSteps(count)
                try? await Task.sleep(for: .seconds(1))
            }
        }
        refreshLiveActivity()
    }

    /// Leaves the walk only after the Mac has already ended it. The phone cannot end a break.
    func cancelBreak(fromRemote: Bool = false) {
        guard fromRemote, phase != .idle, phase != .complete else { return }
        abandonWalk()
    }

    func retryUnlock() {
        ble.sendUnlock(steps: steps, aptResetCompleted: aptResetCompleted)
        phase = .sending
        refreshLiveActivity()
    }

    func adoptSteps(_ liveSteps: Int) {
        let remote = max(0, liveSteps)
        carriedSteps = max(carriedSteps, remote)
        guard phase == .walking else { return }
        applyTotal(remote, broadcast: false)
    }

#if targetEnvironment(simulator)
    func debugAddSteps(_ amount: Int = 10) {
        applyTotal(steps + amount, broadcast: true)
    }
#endif

    func handleSteps(_ localSinceJoin: Int) {
        guard phase == .walking else { return }
        applyTotal(stepBaseline + max(0, localSinceJoin), broadcast: true)
    }

    func applyTotal(_ total: Int, broadcast: Bool) {
        let merged = min(settings.stepTarget, max(steps, max(0, total)))
        guard merged > steps else { return }
        steps = merged
        carriedSteps = max(carriedSteps, steps)
        if broadcast {
            companion?.pingSteps(steps)
            ble.sendSteps(steps)
        }
        if steps >= settings.stepTarget {
            stepCounter.stop()
            if settings.aptResetEnabled {
                beginAPT()
            } else {
                aptResetCompleted = false
                finishResetAndUnlock()
            }
        }
        refreshLiveActivity()
    }

    func refreshLocalSteps() {
        let origin = stepOrigin
        Task { @MainActor [weak self] in
            guard let self else { return }
            let count = await self.stepCounter.cumulativeSteps(since: origin)
            self.handleSteps(count)
        }
    }
}
