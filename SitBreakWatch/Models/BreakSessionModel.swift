import Foundation
import Observation
import SitBreakCore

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
    var isConnected = false
    var needsRetry = false
    private(set) var successHapticTick = 0
    private(set) var todayBreaks = 0
    private(set) var todaySteps = 0

    let ble: any MacUnlockTransport
    let notifier: any BreakNotifying
    let cues = [
        "Stand tall. Tuck your pelvis.",
        "Hip-flexor stretch."
    ]

    private let runtime: any ExtendedRuntimeRunning
    private let stepCounter: any StepCounting
    private weak var companion: (any CompanionLinking)?
    private var stepTask: Task<Void, Never>?
    private var stepPoll: Task<Void, Never>?
    private var aptTask: Task<Void, Never>?
    private var cueTask: Task<Void, Never>?
    private let dayLog = CompanionDayLog()
    private var countedBreak = false
    private var hapticPlayed = false
    private var sawMacBreak = false
    private var alertPlan = BreakAlertPlanner()
    /// Steps that arrived before this watch entered the walk, usually from the phone.
    private var carriedSteps = 0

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

    var countdownText: String {
        guard let macStatus else { return "—" }
        guard let time = macStatus.split(separator: " ").last, time.contains(":") else { return "—" }
        return String(time)
    }

    var todayLine: String {
        let breakWord = todayBreaks == 1 ? "break" : "breaks"
        let stepWord = todaySteps == 1 ? "step" : "steps"
        return "\(todayBreaks) \(breakWord) · \(todaySteps) \(stepWord)"
    }

    var currentCue: String {
        cues[cueIndex % cues.count]
    }

    init(
        ble: (any MacUnlockTransport)? = nil,
        stepCounter: (any StepCounting)? = nil,
        runtime: (any ExtendedRuntimeRunning)? = nil,
        notifier: (any BreakNotifying)? = nil
    ) {
        let ble = ble ?? MacUnlockClient()
        let stepCounter = stepCounter ?? PedometerStepCounter()
        let runtime = runtime ?? ExtendedRuntimeController()
        let notifier = notifier ?? WatchBreakNotifier()
        self.ble = ble
        self.stepCounter = stepCounter
        self.runtime = runtime
        self.notifier = notifier
        ble.onBreakStarted = { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let alreadyWalking = self.phase != .idle
                self.startBreak(fromRemote: true)
                guard !alreadyWalking else { return }
                self.performAlert(self.alertPlan.breakStarted(stepTarget: self.settings.stepTarget))
                self.companion?.pingStartBreak()
            }
        }
        ble.onUnlocked = { [weak self] in
            Task { @MainActor in
                self?.markUnlocked()
            }
        }
        ble.onStateChanged = { [weak self] in
            Task { @MainActor in
                self?.syncBLE()
            }
        }
        notifier.requestPermission()
        syncBLE()
        let today = dayLog.today()
        todayBreaks = today.breaks
        todaySteps = today.steps
    }

    func attachCompanion(_ link: any CompanionLinking) {
        companion = link
        link.activate()
    }

    func setPostureResetEnabled(_ enabled: Bool) {
        var next = settings
        next.aptResetEnabled = enabled
        next.aptResetDuration = 30
        settings = next
        settings.save()
        ble.sendConfig(stepTarget: settings.stepTarget, aptResetEnabled: enabled)
    }

    private func syncBLE() {
        connectionLabel = ble.connectionLabel
        macStatus = ble.macStatus
        isConnected = ble.isConnected
        needsRetry = ble.needsRetry
        if let steps = ble.remoteStepTarget, steps != settings.stepTarget {
            settings.stepTarget = steps
        }
        if let apt = ble.remoteAPTResetEnabled, apt != settings.aptResetEnabled {
            settings.aptResetEnabled = apt
        }
        if phase == .walking, ble.remoteLiveSteps > steps {
            adoptSteps(ble.remoteLiveSteps)
        }
        // A disconnect clears the packet but the walk keeps going until a real status says it ended.
        // Arm or clear the alert before a skip ping, so the end is the last thing the phone hears.
        if ble.isConnected {
            syncBreakAlert()
            handleMacPhase(ble.remotePhase)
        }
    }

    func applyRemoteDue(_ date: Date?, stepTarget: Int) {
        performAlert(alertPlan.receiveDue(date, stepTarget: stepTarget))
    }

    func applyRemoteBreakStarted(stepTarget: Int) {
        performAlert(alertPlan.breakStarted(stepTarget: stepTarget))
    }

    private func syncBreakAlert() {
        guard isConnected else { return }
        performAlert(alertPlan.receiveDue(ble.breakDueAt, stepTarget: settings.stepTarget))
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
        carriedSteps = max(carriedSteps, max(0, liveSteps))
        guard phase == .walking else { return }
        mergeSteps(liveSteps, broadcast: false)
    }

    private func handleMacPhase(_ macPhase: SitBreakPhase) {
        switch macPhase {
        case .dimRamp, .activeBreak:
            sawMacBreak = true
        case .skipped:
            guard phase == .walking || phase == .aptReset || phase == .sending else { return }
            cancelBreak(fromRemote: true)
        case .idle, .sitting, .approachingLock:
            // Skip returns to sitting within a tick, so a missed "skipped" packet
            // still ends the walk. Leave the complete screen alone.
            guard sawMacBreak else { return }
            let shouldEnd = phase == .walking || phase == .aptReset
            sawMacBreak = false
            guard shouldEnd else { return }
            cancelBreak(fromRemote: true)
        }
    }

    func onIdleAppear() {
        ble.keepAlive()
    }

    func onIdleDisappear() {
        guard phase == .idle else { return }
        ble.sleep()
    }

    func startBreak(fromRemote: Bool = false, relayToMac: Bool = false) {
        let tellMac = !fromRemote || relayToMac
        guard phase == .idle else {
            if tellMac { ble.sendStartBreak() }
            return
        }
        guard canStartBreak else { return }
        hapticPlayed = false
        countedBreak = false
        aptResetCompleted = false
        let carried = max(carriedSteps, ble.remoteLiveSteps)
        steps = 0
        carriedSteps = 0
        phase = .walking
        ble.prepareForBreak()
        if tellMac { ble.sendStartBreak() }
        if !fromRemote { companion?.pingStartBreak() }
        if carried > 0 { mergeSteps(carried, broadcast: false) }
        runtime.onExpired = nil
        runtime.startFromUserAction()
        let origin = Date()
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
        guard fromRemote, phase != .idle else { return }
        stopMotionAndTimers()
        runtime.invalidate()
        phase = .idle
        steps = 0
        carriedSteps = 0
        aptSecondsRemaining = 0
        sawMacBreak = false
        companion?.pingEndBreak()
    }

    func retryUnlock() {
        ble.sendUnlock(steps: steps, aptResetCompleted: aptResetCompleted)
        phase = .sending
    }

    /// Leaves the posture timer and unlocks. This does not end the break early.
    func skipPosture() {
        guard phase == .aptReset else { return }
        aptResetCompleted = false
        finishResetAndUnlock()
    }

    private func markUnlocked() {
        let wasActive = phase == .walking || phase == .aptReset || phase == .sending
        if wasActive, !countedBreak {
            countedBreak = true
            dayLog.record(steps: steps)
            let today = dayLog.today()
            todayBreaks = today.breaks
            todaySteps = today.steps
        }
        phase = .complete
        stopMotionAndTimers()
        runtime.invalidate()
        playSuccessHapticOnce()
    }

    func finishAndSleep() {
        stopMotionAndTimers()
        runtime.invalidate()
        ble.sleep()
        phase = .idle
        steps = 0
    }

#if targetEnvironment(simulator)
    func debugAddSteps(_ amount: Int = 10) {
        handleSteps(steps + amount)
    }
#endif

    private func handleSteps(_ liveSteps: Int) {
        guard phase == .walking else { return }
        mergeSteps(liveSteps, broadcast: true)
    }

    private func mergeSteps(_ liveSteps: Int, broadcast: Bool) {
        let merged = min(settings.stepTarget, max(steps, liveSteps))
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
    }

    private func beginAPT() {
        phase = .aptReset
        aptSecondsRemaining = Int(settings.aptResetDuration.rounded())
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

    private func tickAPT() {
        guard phase == .aptReset else { return }
        if aptSecondsRemaining <= 1 {
            aptResetCompleted = true
            finishResetAndUnlock()
            return
        }
        aptSecondsRemaining -= 1
    }

    private func finishResetAndUnlock() {
        stopTimers()
        phase = .sending
        ble.sendUnlock(steps: max(steps, settings.stepTarget), aptResetCompleted: aptResetCompleted)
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
}
