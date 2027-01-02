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
    var pairingMessage = CompanionPairingCopy.waiting
    var macStatus: String?
    var isConnected = false
    var microphoneInUse = false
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

    let runtime: any ExtendedRuntimeRunning
    let stepCounter: any StepCounting
    weak var companion: (any CompanionLinking)?
    var stepTask: Task<Void, Never>?
    var stepPoll: Task<Void, Never>?
    var aptTask: Task<Void, Never>?
    var cueTask: Task<Void, Never>?
    let dayLog = CompanionDayLog()
    var countedBreak = false
    var hapticPlayed = false
    var sawMacBreak = false
    var walkReachability = WalkReachability(isPaired: true, isWatchAppInstalled: true, isReachable: true)
    var walkDecision = WalkOwnerDecision(owner: .watch)
    var lastPeerOwner: WalkOwner?
    var lastPeerProgressAt: Date?
    var handoverTask: Task<Void, Never>?
    var alertPlan = BreakAlertPlanner()

    var walkOwner: WalkOwner { walkDecision.owner }
    var isCountingWalk: Bool { walkDecision.isCounting(on: .watch) }
    /// Steps that arrived before this watch entered the walk, usually from the phone.
    var carriedSteps = 0
    /// Remote total at the moment this watch's pedometer started. New steps add to it.
    var stepBaseline = 0
    var stepOrigin = Date()
    var aptDeadline: Date?
    var wasLinked = false

    var macLinkLabel: String {
        CompanionMacCopy.linkLabel(phase: phase, connectionLabel: connectionLabel)
    }

    var canStartBreak: Bool {
        !MacPresence(isConnected: isConnected, connectionLabel: connectionLabel).blocksNewBreak
    }

    /// watchOS 11 waits for Start / Double Tap before the 30s clock. watchOS 10 starts immediately.
    var postureAwaitingStart: Bool {
        phase == .aptReset && aptDeadline == nil
    }

    var watchPrimaryAction: WatchPrimaryAction? {
        WatchPrimaryActionPolicy.resolve(
            phase: phase,
            canStartBreak: canStartBreak,
            microphoneInUse: microphoneInUse,
            postureAwaitingStart: postureAwaitingStart
        )
    }

    var stepProgress: Double {
        guard settings.stepTarget > 0 else { return 0 }
        return min(1, Double(steps) / Double(settings.stepTarget))
    }

    var countdownText: String {
        CompanionMacCopy.countdownText(from: macStatus)
    }

    var todayLine: String {
        CompanionMacCopy.todayLine(breaks: todayBreaks, steps: todaySteps)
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
                let alreadyWalking = self.phase == .walking || self.phase == .aptReset || self.phase == .sending
                self.startBreak(
                    fromRemote: true,
                    declaredOwner: alreadyWalking ? self.lastPeerOwner : nil
                )
                guard !alreadyWalking else { return }
                self.performAlert(self.alertPlan.breakStarted(stepTarget: self.settings.stepTarget))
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
        ble.onPaired = { [weak self] credential in
            Task { @MainActor in
                self?.storePairedCredential(credential)
            }
        }
        ble.onPairingFailed = { [weak self] message in
            Task { @MainActor in
                self?.pairingMessage = message
            }
        }
        ble.onPairingCheck = { [weak self] message in
            Task { @MainActor in
                self?.pairingMessage = message
            }
        }
        ble.onCredentialInvalidated = { [weak self] in
            Task { @MainActor in
                self?.storePairedCredential(nil)
            }
        }
        if let stored = PairingCredentialStore.load() {
            ble.applyPairedCredential(stored)
            pairingMessage = CompanionPairingCopy.paired
        } else {
            ble.applyPairedCredential(nil)
            ble.beginAutoPairing()
            pairingMessage = CompanionPairingCopy.waiting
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

    func storePairedCredential(_ credential: PairedMacCredential?) {
        PairingCredentialStore.save(credential)
        ble.applyPairedCredential(credential)
        if credential != nil {
            pairingMessage = CompanionPairingCopy.paired
            return
        }
        pairingMessage = CompanionPairingCopy.waiting
        ble.beginAutoPairing()
    }

    func applyPairedCredentialFromPhone(_ credential: PairedMacCredential?, clears: Bool) {
        if clears {
            storePairedCredential(nil)
            return
        }
        if let credential {
            storePairedCredential(credential)
        }
    }

    func setPostureResetEnabled(_ enabled: Bool) {
        var next = settings
        next.aptResetEnabled = enabled
        next.aptResetDuration = 30
        settings = next
        settings.save()
        ble.sendConfig(
            stepTarget: settings.stepTarget,
            aptResetEnabled: enabled,
            sitDurationMinutes: nil,
            holdForMicrophone: nil,
            showLiveActivity: nil
        )
    }

    func onIdleAppear() {
        ble.keepAlive()
    }

    func onIdleDisappear() {
        guard phase == .idle else { return }
        ble.sleep()
    }

    func foregrounded() {
        keepRuntimeAlive()
        if phase == .walking, isCountingWalk {
            refreshLocalSteps()
        }
        tickAPT()
    }

    func markUnlocked() {
        let already = phase == .complete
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
        runtime.onExpired = nil
        runtime.invalidate()
        lastPeerOwner = nil
        playSuccessHapticOnce()
        guard !already else { return }
        notifier.clear()
        companion?.pingEndBreak()
    }

    func playSuccessHapticOnce() {
        guard !hapticPlayed else { return }
        hapticPlayed = true
        successHapticTick += 1
    }
}
