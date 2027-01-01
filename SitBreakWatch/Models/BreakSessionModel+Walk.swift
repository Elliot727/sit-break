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
        countedBreak = false
        aptResetCompleted = false
        let seeded = BreakWalkMerge.baseline(
            carried: carriedSteps,
            remoteLiveSteps: ble.remoteLiveSteps,
            stepTarget: settings.stepTarget
        )
        steps = 0
        carriedSteps = seeded.carried
        stepBaseline = seeded.baseline
        stepOrigin = Date()
        phase = .walking
        ble.prepareForBreak()
        if tellMac { ble.sendStartBreak() }
        if !fromRemote { companion?.pingStartBreak() }
        if stepBaseline > 0 { applyTotal(stepBaseline, broadcast: false) }
        runtime.onExpired = nil
        runtime.startFromUserAction()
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
    }

    /// Leaves the walk only after the Mac has already ended it. The watch cannot end a break.
    func cancelBreak(fromRemote: Bool = false) {
        guard fromRemote, phase != .idle, phase != .complete else { return }
        abandonWalk()
    }

    func adoptSteps(_ liveSteps: Int) {
        let adopted = BreakWalkMerge.adopt(carried: carriedSteps, liveSteps: liveSteps)
        carriedSteps = adopted.carried
        guard phase == .walking else { return }
        applyTotal(adopted.remote, broadcast: false)
    }

#if targetEnvironment(simulator)
    func debugAddSteps(_ amount: Int = 10) {
        applyTotal(steps + amount, broadcast: true)
    }
#endif

    func handleSteps(_ localSinceJoin: Int) {
        guard phase == .walking else { return }
        applyTotal(BreakWalkMerge.localTotal(baseline: stepBaseline, localSinceJoin: localSinceJoin), broadcast: true)
    }

    func applyTotal(_ total: Int, broadcast: Bool) {
        guard let merged = BreakWalkMerge.applied(
            current: steps,
            incoming: total,
            stepTarget: settings.stepTarget,
            carried: carriedSteps
        ) else { return }
        steps = merged.steps
        carriedSteps = merged.carried
        if broadcast {
            companion?.pingSteps(steps)
            ble.sendSteps(steps)
        }
        if steps >= settings.stepTarget {
            stepCounter.stop()
            if settings.aptResetEnabled {
                if #available(watchOS 11.0, *) {
                    prepareAPT()
                } else {
                    beginAPT()
                }
            } else {
                aptResetCompleted = false
                finishResetAndUnlock()
            }
        }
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
