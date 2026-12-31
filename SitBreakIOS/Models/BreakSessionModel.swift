import Foundation
import Observation
import SitBreakCore
import UIKit

@Observable
@MainActor
final class BreakSessionModel {
    var phase: CompanionBreakPhase = .idle
    var steps: Int = 0
    var aptSecondsRemaining: Int = 0
    var cueIndex: Int = 0
    var settings: SitBreakSettings = .load()
    var aptResetCompleted: Bool = false
    var connectionLabel: String = "Mac idle"
    var macStatus: String?
    var microphoneInUse = false
    var isConnected = false
    var needsRetry = false
    private(set) var successHapticTick = 0

    let ble: any MacUnlockTransport
    let cues = [
        "Stand tall. Tuck your pelvis.",
        "Hip-flexor stretch."
    ]

    private let stepCounter: any StepCounting
    private let notifier: any BreakNotifying
    private weak var companion: (any CompanionLinking)?
    private var stepTask: Task<Void, Never>?
    private var stepPoll: Task<Void, Never>?
    private var aptTask: Task<Void, Never>?
    private var cueTask: Task<Void, Never>?
    private var hapticPlayed = false
    private var sawMacBreak = false
    private var alertPlan = BreakAlertPlanner()
    /// Steps that arrived before this phone entered the walk, usually from the watch.
    private var carriedSteps = 0
    /// Remote total at the moment this phone's pedometer started. New steps add to it.
    private var stepBaseline = 0
    private var stepOrigin = Date()
    private var aptDeadline: Date?
    private var wasLinked = false
    private var backgroundHold: UIBackgroundTaskIdentifier = .invalid

    /// Shown during a break so a dropped link does not look like the walk stopped.
    var macLinkLabel: String {
        let inBreak = phase == .walking || phase == .aptReset || phase == .sending
        guard inBreak else { return connectionLabel }
        switch connectionLabel {
        case "Mac connected", "Unlock sent", "Connecting…", "Bluetooth off", "Bluetooth access denied", "Unlock not sent":
            return connectionLabel
        default:
            return "Mac disconnected. Still counting."
        }
    }

    var canStartBreak: Bool {
        !MacPresence(isConnected: isConnected, connectionLabel: connectionLabel).blocksNewBreak
    }

    var stepProgress: Double {
        guard settings.stepTarget > 0 else { return 0 }
        return min(1, Double(steps) / Double(settings.stepTarget))
    }

    /// `29:37` while the Mac is counting. An em dash when it is not.
    var countdownText: String {
        guard let macStatus else { return "—" }
        guard let time = macStatus.split(separator: " ").last, time.contains(":") else { return "—" }
        return String(time)
    }

    var currentCue: String {
        cues[cueIndex % cues.count]
    }

    init(
        ble: (any MacUnlockTransport)? = nil,
        stepCounter: (any StepCounting)? = nil,
        notifier: (any BreakNotifying)? = nil
    ) {
        let ble = ble ?? MacUnlockClient()
        let stepCounter = stepCounter ?? PedometerStepCounter()
        let notifier = notifier ?? IOSBreakNotifier()
        self.ble = ble
        self.stepCounter = stepCounter
        self.notifier = notifier
        ble.onBreakStarted = { [weak self] _ in
            Task { @MainActor in
                self?.handleMacBreakStarted()
            }
        }
        ble.onUnlocked = { [weak self] in
            Task { @MainActor in
                self?.showComplete()
            }
        }
        ble.onStateChanged = { [weak self] in
            Task { @MainActor in
                self?.syncBLE()
            }
        }
        if let fired = (notifier as? IOSBreakNotifier)?.rearmStoredAlert() {
            alertPlan.suppressDuplicates(since: fired)
        }
        syncBLE()
    }

    func setPostureResetEnabled(_ enabled: Bool) {
        var next = settings
        next.aptResetEnabled = enabled
        next.aptResetDuration = 30
        settings = next
        pushSettings()
    }

    func setSitMinutes(_ minutes: Int) {
        var next = settings
        next.sitDurationMinutes = min(60, max(15, minutes))
        settings = next
        pushSettings()
    }

    func setStepTarget(_ steps: Int) {
        var next = settings
        next.stepTarget = min(500, max(50, steps))
        settings = next
        pushSettings()
    }

    func setHoldForMicrophone(_ enabled: Bool) {
        var next = settings
        next.holdForMicrophone = enabled
        settings = next
        pushSettings()
    }

    private func pushSettings() {
        settings.save()
        ble.sendConfig(
            stepTarget: settings.stepTarget,
            aptResetEnabled: settings.aptResetEnabled,
            sitDurationMinutes: settings.sitDurationMinutes,
            holdForMicrophone: settings.holdForMicrophone
        )
    }

    func attachCompanion(_ link: any CompanionLinking) {
        companion = link
        link.activate()
    }

    func onIdleAppear() {
        ble.keepAlive()
    }

    func onIdleDisappear() {}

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

    func foregrounded() {
        if phase == .walking {
            refreshLocalSteps()
        }
        tickAPT()
    }

    func retryUnlock() {
        ble.sendUnlock(steps: steps, aptResetCompleted: aptResetCompleted)
        phase = .sending
        refreshLiveActivity()
    }

    /// Leaves the posture timer and unlocks. This does not end the break early.
    func skipPosture() {
        guard phase == .aptReset else { return }
        aptResetCompleted = false
        finishResetAndUnlock()
    }

    func finishAndSleep() {
        stopMotionAndTimers()
        endBackgroundHold()
        ble.sleep()
        phase = .idle
        steps = 0
        carriedSteps = 0
        stepBaseline = 0
        aptDeadline = nil
        sawMacBreak = false
        refreshLiveActivity()
    }

    private func showComplete() {
        let already = phase == .complete
        phase = .complete
        stopMotionAndTimers()
        endBackgroundHold()
        playSuccessHapticOnce()
        guard !already else { return }
        notifier.clear()
        companion?.pingEndBreak()
        refreshLiveActivity()
    }

    private func abandonWalk() {
        stopMotionAndTimers()
        endBackgroundHold()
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

    private func holdBackground() {
        guard backgroundHold == .invalid else { return }
        backgroundHold = UIApplication.shared.beginBackgroundTask(withName: "sitbreak.posture") { [weak self] in
            Task { @MainActor in
                self?.tickAPT()
                self?.endBackgroundHold()
            }
        }
    }

    private func endBackgroundHold() {
        guard backgroundHold != .invalid else { return }
        UIApplication.shared.endBackgroundTask(backgroundHold)
        backgroundHold = .invalid
    }

#if targetEnvironment(simulator)
    func debugAddSteps(_ amount: Int = 10) {
        applyTotal(steps + amount, broadcast: true)
    }
#endif

    private func syncBLE() {
        connectionLabel = ble.connectionLabel
        macStatus = ble.macStatus
        microphoneInUse = ble.microphoneInUse
        isConnected = ble.isConnected
        needsRetry = ble.needsRetry
        if let steps = ble.remoteStepTarget, steps != settings.stepTarget {
            settings.stepTarget = steps
        }
        if let apt = ble.remoteAPTResetEnabled, apt != settings.aptResetEnabled {
            settings.aptResetEnabled = apt
        }
        if let sit = ble.remoteSitDuration {
            let minutes = Int((sit / 60).rounded())
            if minutes != settings.sitDurationMinutes {
                settings.sitDurationMinutes = minutes
            }
        }
        if let hold = ble.remoteHoldForMicrophone, hold != settings.holdForMicrophone {
            settings.holdForMicrophone = hold
        }
        if phase == .walking, ble.remoteLiveSteps > steps {
            adoptSteps(ble.remoteLiveSteps)
        }
        let linked = ble.isConnected
        if phase == .walking, linked, !wasLinked {
            refreshLocalSteps()
        }
        wasLinked = linked
        // A disconnect clears the packet but the walk keeps going until a real status says it ended.
        // Arm or clear the alert before a skip ping, so the end is the last thing the watch hears.
        if linked {
            syncBreakAlert()
            handleMacPhase(ble.remotePhase)
        }
        refreshLiveActivity()
    }

    func applyRemoteDue(_ date: Date?, stepTarget: Int) {
        performAlert(alertPlan.receiveDue(date, stepTarget: stepTarget))
    }

    func applyRemoteBreakStarted(stepTarget: Int) {
        performAlert(alertPlan.breakStarted(stepTarget: stepTarget))
    }

    private func syncBreakAlert() {
        guard isConnected else { return }
        // The break status has no due time. Clearing it here drops the scheduled
        // banner before breakStarted can see it, and a second banner is posted.
        switch ble.remotePhase {
        case .activeBreak:
            return
        default:
            performAlert(alertPlan.receiveDue(ble.breakDueAt, stepTarget: settings.stepTarget))
        }
    }

    private func performAlert(_ command: BreakAlertCommand) {
        switch command {
        case .none:
            return
        case .cancelScheduled:
            notifier.scheduleBreakDue(at: nil, stepTarget: settings.stepTarget)
            companion?.pingBreakDue(nil, stepTarget: settings.stepTarget)
        case .schedule(let date, let steps):
            notifier.scheduleBreakDue(at: date, stepTarget: steps)
            companion?.pingBreakDue(date, stepTarget: steps)
        case .deliverNow(let steps):
            notifier.scheduleBreakDue(at: nil, stepTarget: steps)
            notifier.notifyBreakStarted(stepTarget: steps)
            companion?.pingBreakDue(Date(), stepTarget: steps)
        }
    }

    func adoptSteps(_ liveSteps: Int) {
        let remote = max(0, liveSteps)
        carriedSteps = max(carriedSteps, remote)
        guard phase == .walking else { return }
        applyTotal(remote, broadcast: false)
    }

    private func handleMacPhase(_ macPhase: SitBreakPhase) {
        switch macPhase {
        case .activeBreak:
            sawMacBreak = true
        case .skipped:
            guard phase == .walking || phase == .aptReset || phase == .sending else { return }
            abandonWalk()
        case .idle, .sitting, .approachingLock:
            // Skip returns to sitting within a tick, so a missed "skipped" packet
            // still ends the walk. Leave the complete screen alone.
            guard sawMacBreak else { return }
            if phase == .sending {
                sawMacBreak = false
                showComplete()
                return
            }
            let shouldEnd = phase == .walking || phase == .aptReset
            sawMacBreak = false
            guard shouldEnd else { return }
            abandonWalk()
        }
    }

    private func handleMacBreakStarted() {
        let alreadyWalking = phase == .walking || phase == .aptReset || phase == .sending
        startBreak(fromRemote: true)
        guard !alreadyWalking else { return }
        performAlert(alertPlan.breakStarted(stepTarget: settings.stepTarget))
        companion?.pingStartBreak()
    }

    private func handleSteps(_ localSinceJoin: Int) {
        guard phase == .walking else { return }
        applyTotal(stepBaseline + max(0, localSinceJoin), broadcast: true)
    }

    private func applyTotal(_ total: Int, broadcast: Bool) {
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

    private func refreshLocalSteps() {
        let origin = stepOrigin
        Task { @MainActor [weak self] in
            guard let self else { return }
            let count = await self.stepCounter.cumulativeSteps(since: origin)
            self.handleSteps(count)
        }
    }

    private func beginAPT() {
        phase = .aptReset
        aptDeadline = Date().addingTimeInterval(settings.aptResetDuration)
        aptSecondsRemaining = max(1, Int(settings.aptResetDuration.rounded()))
        holdBackground()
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

    private func tickAPT() {
        guard phase == .aptReset, let aptDeadline else { return }
        let left = aptDeadline.timeIntervalSinceNow
        if left <= 0 {
            aptResetCompleted = true
            finishResetAndUnlock()
            return
        }
        aptSecondsRemaining = max(1, Int(left.rounded()))
    }

    private func finishResetAndUnlock() {
        stopTimers()
        phase = .sending
        ble.sendUnlock(steps: max(steps, settings.stepTarget), aptResetCompleted: aptResetCompleted)
        refreshLiveActivity()
    }

    private func playSuccessHapticOnce() {
        guard !hapticPlayed else { return }
        hapticPlayed = true
        successHapticTick += 1
    }

    private func stopTimers() {
        aptTask?.cancel()
        aptTask = nil
        cueTask?.cancel()
        cueTask = nil
        aptSecondsRemaining = 0
    }

    private func stopMotionAndTimers() {
        stepTask?.cancel()
        stepTask = nil
        stepPoll?.cancel()
        stepPoll = nil
        stepCounter.stop()
        stopTimers()
    }

    private func refreshLiveActivity() {
        PhoneLiveActivity.sync(liveActivityState())
    }

    private func liveActivityState() -> BreakActivityAttributes.ContentState? {
        switch phase {
        case .walking:
            return BreakActivityAttributes.ContentState(
                title: "Walking",
                value: "\(steps)",
                caption: "of \(settings.stepTarget) steps",
                progress: stepProgress,
                symbol: "figure.walk"
            )
        case .aptReset:
            let duration = settings.aptResetDuration
            let end = aptDeadline ?? Date().addingTimeInterval(duration)
            let start = end.addingTimeInterval(-duration)
            let remaining = duration > 0 ? min(1, max(0, end.timeIntervalSinceNow / duration)) : 0
            return BreakActivityAttributes.ContentState(
                title: "Posture reset",
                value: "\(aptSecondsRemaining)",
                caption: "seconds",
                progress: remaining,
                rangeStart: start,
                rangeEnd: end,
                countsDown: end > start,
                symbol: "figure.stand"
            )
        case .sending:
            return BreakActivityAttributes.ContentState(
                title: "Unlocking",
                value: "\(steps)",
                caption: "steps walked",
                progress: 1,
                symbol: "lock.open"
            )
        case .complete:
            return BreakActivityAttributes.ContentState(
                title: "Done",
                value: "\(steps)",
                caption: "steps walked",
                progress: 1,
                symbol: "checkmark"
            )
        case .idle:
            return idleLiveActivity()
        }
    }

    private func idleLiveActivity() -> BreakActivityAttributes.ContentState? {
        let paused = microphoneInUse || macStatus?.hasPrefix("Paused") == true
        if let end = ble.breakDueAt, let duration = ble.remoteSitDuration, duration > 0, !paused {
            let start = end.addingTimeInterval(-duration)
            let time = end.formatted(date: .omitted, time: .shortened)
            return BreakActivityAttributes.ContentState(
                title: "Sitting",
                value: "",
                caption: "Break at \(time)",
                progress: 1,
                rangeStart: start,
                rangeEnd: end,
                countsDown: true,
                symbol: "timer"
            )
        }
        guard let seconds = PhoneClock.seconds(from: countdownText) else { return nil }
        let total = max(1, settings.sitDurationMinutes * 60)
        return BreakActivityAttributes.ContentState(
            title: microphoneInUse ? "On hold" : "Sitting",
            value: countdownText,
            caption: paused ? "Paused" : PhoneClock.breakAt(remaining: seconds),
            progress: min(1, Double(seconds) / Double(total)),
            symbol: microphoneInUse ? "mic.fill" : "timer"
        )
    }
}
