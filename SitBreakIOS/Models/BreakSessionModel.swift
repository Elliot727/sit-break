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
    var microphoneInUse = false
    var isConnected = false
    var needsRetry = false
    var watchCompanionStatus: WatchCompanionStatus = .unknown
    var walkReachability = WalkReachability()
    var walkDecision = WalkOwnerDecision(owner: .phone)
    var lastWatchProgressAt: Date?
    /// Watch claimed this break or sent WC / Mac BLE progress. Silence after that is not a steal.
    var watchHasSignaledThisBreak = false
    var handoverTask: Task<Void, Never>?
    var successHapticTick = 0
    var pairingMessage = CompanionPairingCopy.waiting

    /// Observable walk owner. Views and Live Activity read this when it changes.
    var walkOwner: WalkOwner { walkDecision.owner }
    var isCountingWalk: Bool { walkDecision.isCounting(on: .phone) }

    let ble: any MacUnlockTransport
    let cues = [
        "Stand tall. Tuck your pelvis.",
        "Hip-flexor stretch."
    ]

    let stepCounter: any StepCounting
    let notifier: any BreakNotifying
    weak var companion: (any CompanionLinking)?
    var stepTask: Task<Void, Never>?
    var stepPoll: Task<Void, Never>?
    var aptTask: Task<Void, Never>?
    var cueTask: Task<Void, Never>?
    var hapticPlayed = false
    var sawMacBreak = false
    var alertPlan = BreakAlertPlanner()
    /// Steps that arrived before this phone entered the walk, usually from the watch.
    var carriedSteps = 0
    /// Remote total at the moment this phone's pedometer started. New steps add to it.
    var stepBaseline = 0
    var stepOrigin = Date()
    var aptDeadline: Date?
    var wasLinked = false
    var backgroundHold = BreakSessionBackgroundHold()

    /// Shown during a break so a dropped link does not look like the walk stopped.
    var macLinkLabel: String {
        BreakSessionMacLinkLabel.text(phase: phase, connectionLabel: connectionLabel)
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
        CompanionMacLink.countdownText(from: macStatus)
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

    func setShowLiveActivity(_ enabled: Bool) {
        var next = settings
        next.showLiveActivity = enabled
        settings = next
        pushSettings()
        refreshLiveActivity()
    }

    func forgetMac() {
        storePairedCredential(nil)
        pairingMessage = CompanionPairingCopy.waiting
        ble.beginAutoPairing()
    }

    func storePairedCredential(_ credential: PairedMacCredential?) {
        PairingCredentialStore.save(credential)
        ble.applyPairedCredential(credential)
        companion?.pingPairing(credential)
        if credential != nil {
            pairingMessage = CompanionPairingCopy.paired
            return
        }
        pairingMessage = CompanionPairingCopy.waiting
        ble.beginAutoPairing()
    }

    func attachCompanion(_ link: any CompanionLinking) {
        companion = link
        link.activate()
        companion?.pingPairing(PairingCredentialStore.load())
    }

    func onIdleAppear() {
        ble.keepAlive()
    }

    func onIdleDisappear() {}

    func foregrounded() {
        if phase == .walking, isCountingWalk {
            refreshLocalSteps()
        }
        tickAPT()
        refreshLiveActivity()
    }
}
