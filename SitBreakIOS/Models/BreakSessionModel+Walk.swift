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
        aptResetCompleted = false
        walkDecision = WalkOwnerDecision(
            owner: WalkOwnerPolicy.startFromPeer(
                device: .phone,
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
            startPedometer(from: stepOrigin)
        } else {
            startHandoverWatch()
        }
        refreshLiveActivity()
    }

    /// Leaves the walk only after the Mac has already ended it. The phone cannot end a break.
    func cancelBreak(fromRemote: Bool = false) {
        guard fromRemote, phase != .idle, phase != .complete else { return }
        abandonWalk()
    }

    func completeFromPeer() {
        guard phase == .walking || phase == .aptReset || phase == .sending else { return }
        showComplete()
    }

    func retryUnlock() {
        guard walkDecision.shouldSendUnlock(on: .phone) else { return }
        walkDecision = walkDecision.notingUnlockSent()
        ble.sendUnlock(steps: steps, aptResetCompleted: aptResetCompleted)
        phase = .sending
        refreshLiveActivity()
    }

    func adoptSteps(_ liveSteps: Int) {
        let adopted = BreakWalkMerge.adopt(carried: carriedSteps, liveSteps: liveSteps)
        carriedSteps = adopted.carried
        lastWatchProgressAt = Date()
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
            guard isCountingWalk else {
                refreshLiveActivity()
                return
            }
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
        guard isCountingWalk else { return }
        let origin = stepOrigin
        Task { @MainActor [weak self] in
            guard let self else { return }
            let count = await self.stepCounter.cumulativeSteps(since: origin)
            self.handleSteps(count)
        }
    }

    func noteWatchReachability(_ reachability: WalkReachability) {
        let appeared = !walkReachability.isReachable && reachability.isReachable
        walkReachability = reachability
        if appeared, phase == .walking || phase == .aptReset || phase == .sending {
            walkDecision = WalkOwnerDecision(
                owner: WalkOwnerPolicy.watchAppeared(current: walkOwner),
                carriedSteps: walkDecision.carriedSteps,
                didSendUnlock: walkDecision.didSendUnlock
            )
            announceWalkOwnerIfCounting()
        }
        if phase == .walking, !isCountingWalk {
            considerHandover(now: Date())
        }
    }

    /// Tells a Watch that just showed up (or just started) that this phone already owns the walk.
    func announceWalkOwnerIfCounting() {
        guard isCountingWalk else { return }
        switch phase {
        case .walking, .aptReset, .sending:
            companion?.pingStartBreak()
        case .idle, .complete:
            break
        }
    }

    func notePeerOwner(_ owner: WalkOwner) {
        let next = WalkOwnerPolicy.applyPeerOwner(current: walkOwner, declared: owner)
        guard next != walkOwner else { return }
        applyOwner(next, carried: steps)
    }

    func startHandoverWatch() {
        lastWatchProgressAt = Date()
        handoverTask?.cancel()
        handoverTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled, self.phase == .walking, !self.isCountingWalk {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled else { return }
                self.considerHandover(now: Date())
            }
        }
    }

    func considerHandover(now: Date) {
        guard phase == .walking, !isCountingWalk else { return }
        let silentFor = now.timeIntervalSince(lastWatchProgressAt ?? now)
        guard let taken = WalkOwnerPolicy.considerHandover(
            current: walkOwner,
            watchReachable: walkReachability.isReachable,
            silentFor: silentFor,
            macLocked: ble.remotePhase == .activeBreak,
            lastKnownSteps: max(steps, ble.remoteLiveSteps)
        ) else { return }
        applyOwner(.phone, carried: taken.carriedSteps)
    }

    func applyOwner(_ owner: WalkOwner, carried: Int) {
        let wasCounting = isCountingWalk
        walkDecision = WalkOwnerDecision(
            owner: owner,
            carriedSteps: carried,
            didSendUnlock: walkDecision.didSendUnlock
        )
        let counting = isCountingWalk
        if wasCounting, !counting {
            stopPedometerOnly()
            stopTimers()
            if phase == .aptReset {
                phase = .walking
            }
            startHandoverWatch()
            return
        }
        guard counting, !wasCounting, phase == .walking else { return }
        let seeded = BreakWalkMerge.baseline(
            carried: carried,
            remoteLiveSteps: ble.remoteLiveSteps,
            stepTarget: settings.stepTarget
        )
        carriedSteps = seeded.carried
        stepBaseline = seeded.baseline
        stepOrigin = Date()
        if stepBaseline > steps {
            applyTotal(stepBaseline, broadcast: false)
        }
        companion?.pingStartBreak()
        if phase == .walking, isCountingWalk, steps >= settings.stepTarget {
            handoverTask?.cancel()
            handoverTask = nil
            if settings.aptResetEnabled {
                beginAPT()
            } else {
                aptResetCompleted = false
                finishResetAndUnlock()
            }
            return
        }
        guard phase == .walking, isCountingWalk else { return }
        startPedometer(from: stepOrigin)
    }

    func startPedometer(from origin: Date) {
        handoverTask?.cancel()
        handoverTask = nil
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
