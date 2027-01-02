import Foundation
import SitBreakCore

extension BreakSessionModel {
    func startBreak(fromRemote: Bool = false, relayToMac: Bool = false, declaredOwner: WalkOwner? = nil) {
        if phase == .complete {
            // The done screen stays until a new break actually starts. A leftover
            // notification tap must not lock the Mac again.
            guard fromRemote else { return }
        } else if phase != .idle {
            if isCountingWalk, relayToMac || !fromRemote, phase == .walking {
                ble.sendStartBreak()
            }
            if let declaredOwner {
                notePeerOwner(declaredOwner)
            }
            return
        }
        guard canStartBreak else { return }
        hapticPlayed = false
        countedBreak = false
        aptResetCompleted = false
        if let declaredOwner {
            lastPeerOwner = declaredOwner
        }
        walkDecision = WalkOwnerDecision(
            owner: WalkOwnerPolicy.startFromPeer(
                device: .watch,
                declaredOwner: declaredOwner,
                reachability: walkReachability
            )
        )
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
        if isCountingWalk {
            ble.sendStartBreak()
        }
        if !fromRemote { companion?.pingStartBreak() }
        if stepBaseline > 0 { applyTotal(stepBaseline, broadcast: false) }
        if isCountingWalk {
            runtime.onExpired = nil
            runtime.startFromUserAction()
            startPedometer(from: stepOrigin)
        } else {
            runtime.invalidate()
        }
    }

    /// Leaves the walk only after the Mac has already ended it. The watch cannot end a break.
    func cancelBreak(fromRemote: Bool = false) {
        guard fromRemote, phase != .idle, phase != .complete else { return }
        abandonWalk()
    }

    func completeFromPeer() {
        guard phase == .walking || phase == .aptReset || phase == .sending else { return }
        markUnlocked()
    }

    func adoptSteps(_ liveSteps: Int) {
        let adopted = BreakWalkMerge.adopt(carried: carriedSteps, liveSteps: liveSteps)
        carriedSteps = adopted.carried
        guard phase == .walking else { return }
        applyTotal(adopted.remote, broadcast: false)
    }

#if targetEnvironment(simulator)
    func debugAddSteps(_ amount: Int = 10) {
        applyTotal(steps + amount, broadcast: isCountingWalk)
    }
#endif

    func handleSteps(_ localSinceJoin: Int) {
        guard phase == .walking, isCountingWalk else { return }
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
        if broadcast, isCountingWalk {
            companion?.pingSteps(steps)
            ble.sendSteps(steps)
        }
        if steps >= settings.stepTarget {
            stepCounter.stop()
            guard isCountingWalk else { return }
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
        guard isCountingWalk else { return }
        let origin = stepOrigin
        Task { @MainActor [weak self] in
            guard let self else { return }
            let count = await self.stepCounter.cumulativeSteps(since: origin)
            self.handleSteps(count)
        }
    }

    func notePeerOwner(_ owner: WalkOwner) {
        lastPeerOwner = owner
        guard phase == .walking || phase == .aptReset || phase == .sending else { return }
        let next = WalkOwnerPolicy.applyPeerOwner(current: walkOwner, declared: owner)
        guard next != walkOwner else { return }
        applyOwner(next)
    }

    func applyOwner(_ owner: WalkOwner) {
        let wasCounting = isCountingWalk
        walkDecision = WalkOwnerDecision(
            owner: owner,
            carriedSteps: steps,
            didSendUnlock: walkDecision.didSendUnlock
        )
        if wasCounting, !isCountingWalk {
            stopPedometerOnly()
            stopTimers()
            runtime.invalidate()
            if phase == .aptReset || phase == .sending {
                phase = .walking
            }
        }
    }

    func startPedometer(from origin: Date) {
        stepTask?.cancel()
        stepPoll?.cancel()
        stepTask = Task { @MainActor [weak self] in
            guard let stream = self?.stepCounter.updates(from: origin) else { return }
            for await liveSteps in stream {
                guard let self else { break }
                self.handleSteps(liveSteps)
            }
        }
        stepPoll = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let origin: Date
                let counter: any StepCounting
                if let self, self.phase == .walking, self.isCountingWalk {
                    origin = self.stepOrigin
                    counter = self.stepCounter
                } else {
                    return
                }
                let count = await counter.cumulativeSteps(since: origin)
                guard !Task.isCancelled else { return }
                self?.handleSteps(count)
                try? await Task.sleep(for: .seconds(1))
            }
        }
    }

    func stopPedometerOnly() {
        stepTask?.cancel()
        stepTask = nil
        stepPoll?.cancel()
        stepPoll = nil
        stepCounter.stop()
    }
}
