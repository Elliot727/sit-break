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
            } else if !isCountingWalk {
                claimWalk()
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
        if !fromRemote { companion?.pingStartBreak() }
        if stepBaseline > 0 { applyTotal(stepBaseline, broadcast: false) }
        if isCountingWalk {
            beginCounting(fromUserAction: !fromRemote)
        } else {
            startPhoneSilenceWatch()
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
        lastPeerProgressAt = Date()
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

    func claimWalk() {
        let claimed = WalkOwnerPolicy.watchClaim(lastKnownSteps: max(steps, ble.remoteLiveSteps))
        applyOwner(claimed.owner)
    }

    func applyOwner(_ owner: WalkOwner) {
        let wasCounting = isCountingWalk
        walkDecision = WalkOwnerDecision(
            owner: owner,
            carriedSteps: max(steps, walkDecision.carriedSteps),
            didSendUnlock: walkDecision.didSendUnlock
        )
        if wasCounting, !isCountingWalk {
            stopPedometerOnly()
            stopTimers()
            runtime.onExpired = nil
            runtime.invalidate()
            if phase == .aptReset || phase == .sending {
                phase = .walking
            }
            startPhoneSilenceWatch()
            return
        }
        guard !wasCounting, isCountingWalk, phase == .walking || phase == .aptReset || phase == .sending else {
            return
        }
        beginCounting(fromUserAction: false)
    }

    func beginCounting(fromUserAction: Bool) {
        handoverTask?.cancel()
        handoverTask = nil
        let seeded = BreakWalkMerge.baseline(
            carried: max(steps, carriedSteps),
            remoteLiveSteps: ble.remoteLiveSteps,
            stepTarget: settings.stepTarget
        )
        carriedSteps = seeded.carried
        stepBaseline = seeded.baseline
        stepOrigin = Date()
        if stepBaseline > steps {
            applyTotal(stepBaseline, broadcast: false)
        }
        ble.sendStartBreak()
        companion?.pingStartBreak()
        runtime.onExpired = { [weak self] in
            self?.keepRuntimeAlive()
        }
        if fromUserAction {
            runtime.startFromUserAction()
        } else {
            runtime.startInBackground()
        }
        if phase == .walking, isCountingWalk, steps >= settings.stepTarget {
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
            return
        }
        guard phase == .walking, isCountingWalk else { return }
        startPedometer(from: stepOrigin)
    }

    func startPhoneSilenceWatch() {
        lastPeerProgressAt = Date()
        handoverTask?.cancel()
        handoverTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled, self.phase == .walking, !self.isCountingWalk {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                self.considerWatchTakeover(now: Date())
            }
        }
    }

    func considerWatchTakeover(now: Date) {
        guard phase == .walking, !isCountingWalk else { return }
        let silentFor = now.timeIntervalSince(lastPeerProgressAt ?? now)
        guard WalkOwnerPolicy.considerWatchTakeover(
            current: walkOwner,
            silentFor: silentFor,
            macLocked: ble.remotePhase == .activeBreak,
            lastKnownSteps: max(steps, ble.remoteLiveSteps)
        ) != nil else { return }
        claimWalk()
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
