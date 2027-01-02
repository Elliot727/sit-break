import AppKit
import Foundation
import Observation
import SitBreakCore

@Observable
@MainActor
final class AppModel {
    private(set) var phase: SitBreakPhase = .idle
    private(set) var tally: DailyTally = DayCounts()
    /// 7×24 average sitting minutes for the retained window. Bind a view to this later.
    private(set) var sitHeatmap: SitHeatmapGrid = .empty
    /// Menu Pause. A call does not clear this, and ending a call does not resume it.
    private var manualPaused = false
    /// Sleep, display sleep, screen lock, or session switch. Counting resumes after return.
    private var sitInterrupted = false
    private var away = AwayTracker()
    private var awayMonitor: AwayEventMonitor?
    private var sitClock = SitClock()
    private var skipHold = SkipHold()
    private var broadcast = CompanionBroadcast()
    private var menuBar: MenuBarPresentation

    var isPaused: Bool { manualPaused || sitClock.microphoneHold }

    /// The countdown is held because the microphone is in use. Manual Pause keeps its own label.
    var isMicrophonePaused: Bool { sitClock.microphoneHold && !manualPaused }
    var skipHoldProgress: Double { skipHold.progress }
    /// Observed countdown. The engine clock itself is not observable, so the menu bar
    /// only refreshes when this string changes (once a second).
    var countdownText: String { menuBar.countdownText }
    var menuBarTitle: String { menuBar.title }
    /// Set when the Mac cannot advertise. The menu shows this instead of the sit status.
    private(set) var radioNote: String?
    /// True while the iPhone or Watch is connected over Bluetooth.
    private(set) var phoneLinked = false
    /// True while a new phone or Watch may bond.
    private(set) var isPairing = false
    private(set) var pairingSecondsRemaining = 0
    /// Check number for the device waiting on Allow. Nil while the window is only listening.
    private(set) var pairingCode: String?
    /// True after the centered intro is dismissed. Linking a device does not set this.
    private(set) var introDismissed = false
    var menuSymbol: String { menuBar.symbol }
    var onInterfaceChange: (() -> Void)?
    /// Opens the pairing window on a later turn. Calling it inside the menu click crashes AppKit.
    var onOpenPairing: (() -> Void)?
    var settings: SitBreakSettings {
        didSet {
            settings.save()
            engine.settings = settings
            if !settings.holdForMicrophone {
                sitClock.releaseMicrophoneHold(phase: phase, engine: engine, clock: clock)
                publish()
            }
        }
    }

    let tallyStore: DailyTallyStore
    let sessionStore: SitSessionStore
    private let engine: SitBreakEngine
    private let clock: ManualClock
    private let idleMonitor: any IdleMeasuring
    private let overlay: any OverlayPresenting
    private let peripheral: any BreakAdvertising
    private let notifier: any BreakNotifying
    private let microphone: any MicrophoneInputChecking
    private var clockTask: Task<Void, Never>?
    private var lastHandledOutcome: SitBreakOutcome?
    /// Steps shown in the menu while a break is on screen.
    private(set) var reportedSteps = 0

    var isBreakActive: Bool {
        phase == .activeBreak
    }

    var formattedCountdown: String { countdownText }

    /// Share of the sit window already spent. Idle stays at zero.
    var sitProgress: Double {
        let duration = settings.sitDuration
        guard duration > 0 else { return 0 }
        if isBreakActive { return 1 }
        let remaining = max(0, duration - engine.accumulatedActiveSit)
        return min(1, max(0, 1 - (remaining / duration)))
    }

    /// Plain pairing line for the menu. The header already names a radio failure.
    var phoneLinkLine: String {
        if radioNote != nil { return "iPhone not linked" }
        if phoneLinked { return "iPhone linked" }
        return "Open Take a Lap on your iPhone"
    }

    /// Shown until the button is pressed. A linked iPhone does not close it.
    var showsCompanionIntro: Bool {
        !introDismissed
    }

    var statusText: String {
        MenuBarPresentation.statusText(
            phase: phase,
            manualPaused: manualPaused,
            microphoneHold: sitClock.microphoneHold
        )
    }

    init(
        tallyStore: DailyTallyStore? = nil,
        sessionStore: SitSessionStore? = nil,
        clock: ManualClock? = nil,
        idleMonitor: (any IdleMeasuring)? = nil,
        overlay: (any OverlayPresenting)? = nil,
        peripheral: (any BreakAdvertising)? = nil,
        notifier: (any BreakNotifying)? = nil,
        microphone: (any MicrophoneInputChecking)? = nil
    ) {
        let loaded = SitBreakSettings.load()
        settings = loaded
        menuBar = MenuBarPresentation(sitDuration: loaded.sitDuration)
        let tallyStore = tallyStore ?? DailyTallyStore()
        let sessionStore = sessionStore ?? SitSessionStore()
        let clock = clock ?? ManualClock(now: Date())
        let idleMonitor = idleMonitor ?? IdleMonitor()
        let overlay = overlay ?? OverlayController()
        let peripheral = peripheral ?? BreakPeripheral()
        let notifier = notifier ?? MacBreakNotifier()
        let microphone = microphone ?? MicrophoneMonitor()
        self.tallyStore = tallyStore
        self.sessionStore = sessionStore
        self.clock = clock
        engine = SitBreakEngine(settings: loaded, clock: clock)
        self.idleMonitor = idleMonitor
        self.overlay = overlay
        self.peripheral = peripheral
        self.notifier = notifier
        self.microphone = microphone
        introDismissed = UserDefaults.standard.bool(forKey: Self.introDismissedKey)
        tally = tallyStore.tally()
        sitHeatmap = sessionStore.heatmap()
        overlay.onSkipHoldChanged = { [weak self] holding in
            Task { @MainActor in
                self?.setSkipHolding(holding)
            }
        }
        overlay.onSkipHoldCompleted = { [weak self] in
            Task { @MainActor in
                self?.completeSkipFromHold()
            }
        }
        peripheral.onUnlock = { [weak self] payload in
            self?.handleUnlock(payload) ?? false
        }
        peripheral.onConfig = { [weak self] payload in
            self?.handleConfig(payload)
        }
        peripheral.onStart = { [weak self] in
            self?.startBreakNow()
        }
        peripheral.onEnd = { [weak self] in
            self?.endBreakFromCompanion()
        }
        peripheral.onSteps = { [weak self] count in
            self?.noteCompanionSteps(count)
        }
        peripheral.onRadioChange = { [weak self] note in
            self?.radioNote = note
        }
        peripheral.onPhoneLink = { [weak self] linked in
            self?.notePhoneLink(linked)
        }
        notifier.requestPermission()
        startAwayMonitor()
        startClock()
    }

    func pairADevice() {
        beginPairingWindow()
        let open = onOpenPairing
        Task { @MainActor in
            open?()
        }
    }

    func beginPairingWindow() {
        peripheral.beginPairing()
        refreshPairing()
    }

    func forgetPairedDevices() {
        peripheral.forgetPairedDevices()
        refreshPairing()
    }

    func allowPendingPairing() {
        peripheral.decidePendingPairing(allowed: true)
        refreshPairing()
    }

    func denyPendingPairing() {
        peripheral.decidePendingPairing(allowed: false)
        refreshPairing()
    }

    func cancelPairingWindow() {
        peripheral.cancelPairingWindow()
        refreshPairing()
    }

    func dismissCompanionIntro() {
        introDismissed = true
        UserDefaults.standard.set(true, forKey: Self.introDismissedKey)
    }

    func notePhoneLink(_ linked: Bool) {
        phoneLinked = linked
    }

    func startBreakNow() {
        guard !isBreakActive else { return }
        manualPaused = false
        sitClock.clearHoldsForForcedBreak()
        sessionStore.endOpenSession(at: Date())
        engine.noteActivity(at: clock.now)
        clock.advance(engine.settings.sitDuration + engine.timing.graceCap)
        engine.tick(now: clock.now)
        publish()
    }

    /// Phone and Watch cannot end a break. Only the Mac skip hold can.
    func endBreakFromCompanion() {}

    func noteCompanionSteps(_ count: Int) {
        guard broadcast.adoptCompanionSteps(count) else { return }
        publish()
    }

    func togglePause() {
        guard !isBreakActive else { return }
        if manualPaused || sitClock.microphoneHold {
            manualPaused = false
            sitClock.resumeFromPauseOrHold(phase: phase, engine: engine, clock: clock, microphone: microphone)
        } else {
            manualPaused = true
            sessionStore.endOpenSession(at: Date())
        }
        publish()
    }

    func quit() {
        prepareForTermination()
        NSApp.terminate(nil)
    }

    func prepareForTermination() {
        sessionStore.endOpenSession(at: Date())
        sitHeatmap = sessionStore.heatmap()
    }

    func worstSitHours(limit: Int = 5) -> [SitHourSlot] {
        SitHeatmap.worstSlots(in: sitHeatmap, limit: limit)
    }

    private func startClock() {
        sitClock.markFrameStart()
        clockTask?.cancel()
        clockTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled {
                self.tick()
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    private func tick() {
        refreshPairing()
        if sitInterrupted {
            // Wall time while asleep or locked is standing, not sit. Keep lastWall
            // current so a later resume does not dump the away gap into the engine.
            sitClock.markFrameStart()
        } else {
            sitClock.advance(
                manualPaused: manualPaused,
                settings: settings,
                engine: engine,
                clock: clock,
                idleMonitor: idleMonitor,
                microphone: microphone
            )
            updateSkipHoldProgress()
        }
        recordOutcomeIfNeeded()
        publish()
    }

    private func setSkipHolding(_ holding: Bool) {
        if holding {
            skipHold.begin(engine: engine, at: clock.now)
        } else if skipHold.progress >= 0.98 {
            completeSkipFromHold()
            return
        } else {
            skipHold.cancel(engine: engine)
        }
        updateSkipHoldProgress()
        recordOutcomeIfNeeded()
        publish()
    }

    private func completeSkipFromHold() {
        skipHold.complete(engine: engine)
        recordOutcomeIfNeeded()
        publish()
    }

    private func updateSkipHoldProgress() {
        if skipHold.update(engine: engine) {
            completeSkipFromHold()
        }
    }

    @discardableResult
    private func handleUnlock(_ payload: SitBreakBLEProtocol.UnlockPayload) -> Bool {
        switch broadcast.handleUnlock(payload, engine: engine, stepTarget: settings.stepTarget) {
        case .unlocked:
            recordOutcomeIfNeeded()
            publish()
            return true
        case .acknowledged:
            return true
        case .rejected:
            return false
        }
    }

    private func handleConfig(_ payload: SitBreakBLEProtocol.ConfigPayload) {
        guard let next = broadcast.applying(payload, to: settings) else { return }
        settings = next
        publish()
    }

    private func refreshPairing() {
        let presentation = peripheral.pairingPresentation(now: Date())
        isPairing = presentation.isPairing
        pairingSecondsRemaining = presentation.remainingSeconds
        pairingCode = presentation.checkCode
    }

    private func recordOutcomeIfNeeded() {
        if engine.lastOutcome == nil {
            lastHandledOutcome = nil
            return
        }
        guard let outcome = engine.lastOutcome, outcome != lastHandledOutcome else { return }
        lastHandledOutcome = outcome
        switch outcome {
        case .hit:
            tallyStore.recordHit()
        case .skip:
            tallyStore.recordSkip()
        }
    }

    private func publish() {
        let previousTitle = menuBar.title
        let previousSymbol = menuBar.symbol
        let previousCountdown = menuBar.countdownText
        let nextPhase = engine.phase
        broadcast.adoptEnginePhase(nextPhase)
        phase = nextPhase
        syncSitSession()
        tally = tallyStore.tally()
        sitHeatmap = sessionStore.heatmap()
        broadcast.resetStepsUnlessBreak(phase)
        reportedSteps = broadcast.companionSteps
        let remaining = max(0, settings.sitDuration - engine.accumulatedActiveSit)
        menuBar.refresh(
            phase: phase,
            remaining: remaining,
            isBreakActive: isBreakActive,
            manualPaused: manualPaused,
            microphoneHold: sitClock.microphoneHold
        )
        overlay.sync(
            phase: phase,
            skipHoldProgress: skipHold.progress,
            settings: settings,
            skipHoldDuration: engine.timing.skipHoldDuration,
            liveSteps: broadcast.companionSteps
        )
        peripheral.noteWritePolicy(
            MacBLEWritePolicy(gate: broadcast.unlockGate, phase: phase, stepTarget: settings.stepTarget)
        )
        peripheral.sync(
            status: broadcast.statusPayload(
                at: Date(),
                phase: phase,
                remaining: remaining,
                accumulatedActiveSit: engine.accumulatedActiveSit,
                isPaused: isPaused,
                microphoneHold: sitClock.microphoneHold,
                settings: settings
            )
        )
        broadcast.notifyWatchIfBreakStarted(
            phase: phase,
            stepTarget: settings.stepTarget,
            notifier: notifier
        )
        if menuBar.title != previousTitle || menuBar.symbol != previousSymbol || menuBar.countdownText != previousCountdown {
            onInterfaceChange?()
        }
    }

    private var isRecordingSit: Bool {
        !isPaused && !sitInterrupted && engine.isCountingSit
    }

    private func syncSitSession() {
        sessionStore.note(counting: isRecordingSit, at: Date())
    }

    private func startAwayMonitor() {
        awayMonitor = AwayEventMonitor(
            onBegan: { @MainActor [weak self] reason, date in
                self?.handleAwayBegan(reason, at: date)
            },
            onEnded: { @MainActor [weak self] reason, date in
                self?.handleAwayEnded(reason, at: date)
            }
        )
    }

    private func handleAwayBegan(_ reason: AwayReason, at date: Date) {
        applyAwayAction(away.began(reason, at: date))
    }

    private func handleAwayEnded(_ reason: AwayReason, at date: Date) {
        applyAwayAction(away.ended(reason, at: date, breakActive: engine.phase == .activeBreak))
        if reason == .systemSleep || reason == .displaySleep {
            // Rebuild after the sit/break decision so GATT is not left on a stale
            // break-phase status or a credited-break overlay.
            peripheral.recoverAfterWake()
        }
    }

    private func applyAwayAction(_ action: AwaySitAction) {
        sitInterrupted = away.isAway
        switch action {
        case .none:
            return
        case .stopAccruing:
            skipHold.cancel(engine: engine)
            sessionStore.endOpenSession(at: Date())
            sitHeatmap = sessionStore.heatmap()
            sitClock.markFrameStart()
        case .resumeSit:
            prepareClockAfterAway()
            if engine.phase == .sitting || engine.phase == .approachingLock {
                engine.noteActivity(at: clock.now)
            }
        case .resetSitTimer:
            prepareClockAfterAway()
            engine.resetSitTimer(at: clock.now)
            if engine.phase == .sitting || engine.phase == .approachingLock {
                engine.noteActivity(at: clock.now)
            }
        case .restoreBreak:
            prepareClockAfterAway()
            overlay.reassertPresentation()
        case .creditBreak:
            prepareClockAfterAway()
            if engine.phase == .activeBreak {
                engine.unlock()
            }
            recordOutcomeIfNeeded()
        }
        publish()
    }

    private func prepareClockAfterAway() {
        sitClock.markFrameStart()
        sitClock.resumeWall = Date()
    }

    private static let introDismissedKey = "sitbreak.mac.intro.dismissed"

    static func format(_ interval: TimeInterval) -> String {
        MenuBarPresentation.format(interval)
    }
}
