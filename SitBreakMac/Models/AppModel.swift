import AppKit
import Foundation
import Observation
import SitBreakCore

@Observable
@MainActor
final class AppModel {
    private(set) var phase: SitBreakPhase = .idle
    private(set) var tally: DailyTally = DayCounts()
    private(set) var isPaused = false
    private(set) var dimProgress: Double = 0
    private(set) var skipHoldProgress: Double = 0
    /// Observed countdown. The engine clock itself is not observable, so the menu bar
    /// only refreshes when this string changes (once a second).
    private(set) var countdownText: String = "30:00"
    private(set) var menuBarTitle: String = "30:00"
    /// Set when the Mac cannot advertise. The menu shows this instead of the sit status.
    private(set) var radioNote: String?
    /// True while the iPhone or Watch is connected over Bluetooth.
    private(set) var phoneLinked = false
    /// True after the centered intro is dismissed. Linking a device does not set this.
    private(set) var introDismissed = false
    private(set) var menuSymbol: String = "timer"
    var onInterfaceChange: (() -> Void)?
    var settings: SitBreakSettings {
        didSet {
            settings.save()
            engine.settings = settings
        }
    }

    let tallyStore: DailyTallyStore
    private let engine: SitBreakEngine
    private let clock: ManualClock
    private let idleMonitor: any IdleMeasuring
    private let overlay: any OverlayPresenting
    private let peripheral: any BreakAdvertising
    private let notifier: any BreakNotifying
    private var clockTask: Task<Void, Never>?
    private var lastWall = Date()
    private var resumeWall: Date?
    private var skipHoldWallStart: Date?
    private var lastHandledOutcome: SitBreakOutcome?
    private var lastNotifiedBreakPhase: SitBreakPhase?
    /// Wall-clock start of the current sit, set once. Rewriting it makes companions
    /// jump the countdown backward.
    private var advertisedStart: Date?
    private var advertisedRemaining = 0
    /// Highest step count reported by a companion during the current break.
    private var companionSteps = 0
    /// Second device can still get a success after the first unlock.
    private var unlockAcceptedUntil: Date?
    /// Steps shown in the menu while a break is on screen.
    private(set) var reportedSteps = 0

    var isBreakActive: Bool {
        phase == .dimRamp || phase == .activeBreak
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
        return "Open Sit Break on your iPhone"
    }

    /// Shown until the button is pressed. A linked iPhone does not close it.
    var showsCompanionIntro: Bool {
        !introDismissed
    }

    var statusText: String {
        if isPaused { return "Paused" }
        switch phase {
        case .idle: return "Idle"
        case .sitting: return "Sitting"
        case .approachingLock: return "Waiting for a pause"
        case .dimRamp: return "Starting break"
        case .activeBreak: return "On a break"
        case .skipped: return "Skipped"
        }
    }

    init(
        tallyStore: DailyTallyStore? = nil,
        clock: ManualClock? = nil,
        idleMonitor: (any IdleMeasuring)? = nil,
        overlay: (any OverlayPresenting)? = nil,
        peripheral: (any BreakAdvertising)? = nil,
        notifier: (any BreakNotifying)? = nil
    ) {
        let loaded = SitBreakSettings.load()
        settings = loaded
        let tallyStore = tallyStore ?? DailyTallyStore()
        let clock = clock ?? ManualClock(now: Date())
        let idleMonitor = idleMonitor ?? IdleMonitor()
        let overlay = overlay ?? OverlayController()
        let peripheral = peripheral ?? BreakPeripheral()
        let notifier = notifier ?? MacBreakNotifier()
        self.tallyStore = tallyStore
        self.clock = clock
        engine = SitBreakEngine(settings: loaded, clock: clock)
        self.idleMonitor = idleMonitor
        self.overlay = overlay
        self.peripheral = peripheral
        self.notifier = notifier
        introDismissed = UserDefaults.standard.bool(forKey: Self.introDismissedKey)
        tally = tallyStore.tally()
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
        countdownText = Self.format(loaded.sitDuration)
        menuBarTitle = countdownText
        startClock()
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
        isPaused = false
        engine.noteActivity(at: clock.now)
        clock.advance(engine.settings.sitDuration + engine.timing.graceCap)
        engine.tick(now: clock.now)
        publish()
    }

    /// Phone and Watch cannot end a break. Only the Mac skip hold can.
    func endBreakFromCompanion() {}

    func noteCompanionSteps(_ count: Int) {
        let next = min(50_000, max(0, count))
        guard next > companionSteps else { return }
        companionSteps = next
        publish()
    }

    func togglePause() {
        guard !isBreakActive else { return }
        isPaused.toggle()
        if !isPaused {
            // Idle measured by CGEvent includes the paused wall time. Cap it so a
            // long pause does not immediately count as a natural break.
            lastWall = Date()
            resumeWall = Date()
            if phase == .sitting || phase == .approachingLock {
                engine.noteActivity(at: clock.now)
            }
        }
        publish()
    }

    func quit() {
        NSApp.terminate(nil)
    }

    private func startClock() {
        lastWall = Date()
        clockTask?.cancel()
        clockTask = Task { @MainActor [weak self] in
            while let self, !Task.isCancelled {
                self.tick()
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    private func tick() {
        let wall = Date()
        let dt = max(0, wall.timeIntervalSince(lastWall))
        lastWall = wall
        if !isPaused {
            clock.advance(dt)
            var idle = idleMonitor.idleSeconds(now: wall)
            if let resumeWall {
                idle = min(idle, wall.timeIntervalSince(resumeWall))
            }
            let phaseNow = engine.phase
            let inSession = phaseNow == .sitting || phaseNow == .approachingLock
            let readyForBreak = phaseNow == .approachingLock && idle >= engine.timing.idleTriggerMin
            if !readyForBreak && (idle < 0.25 || inSession) {
                // Keep counting through reading and other time without keyboard
                // input. A few quiet minutes does not wipe the sit.
                engine.notePresent(idle: idle < 0.25 ? 0 : idle, at: clock.now)
            } else {
                engine.noteIdle(seconds: idle, at: clock.now)
            }
            engine.tick(now: clock.now)
        }
        updateSkipHoldProgress()
        recordOutcomeIfNeeded()
        publish()
    }

    private func setSkipHolding(_ holding: Bool) {
        if holding {
            skipHoldWallStart = Date()
            engine.beginSkipHold(at: clock.now)
        } else if skipHoldProgress >= 0.98 {
            completeSkipFromHold()
            return
        } else {
            engine.cancelSkipHold()
            skipHoldWallStart = nil
        }
        updateSkipHoldProgress()
        recordOutcomeIfNeeded()
        publish()
    }

    private func completeSkipFromHold() {
        engine.skip()
        skipHoldWallStart = nil
        skipHoldProgress = 0
        recordOutcomeIfNeeded()
        publish()
    }

    private func updateSkipHoldProgress() {
        guard let start = skipHoldWallStart else {
            skipHoldProgress = 0
            return
        }
        let duration = max(0.1, engine.timing.skipHoldDuration)
        skipHoldProgress = min(1, Date().timeIntervalSince(start) / duration)
        if skipHoldProgress >= 1 {
            completeSkipFromHold()
        }
    }

    @discardableResult
    private func handleUnlock(_ payload: SitBreakBLEProtocol.UnlockPayload) -> Bool {
        guard payload.command == SitBreakBLEProtocol.unlockCommand else { return false }
        guard payload.steps >= settings.stepTarget else { return false }
        if phase == .dimRamp || phase == .activeBreak {
            // Posture Skip sends aptResetCompleted false and still unlocks. The Mac
            // skip hold is the only path that records a skip.
            engine.unlock()
            unlockAcceptedUntil = Date().addingTimeInterval(45)
            recordOutcomeIfNeeded()
            publish()
            return true
        }
        // The other phone or Watch finished the same break. Accept the write so
        // that device can leave the retry screen. A skip does not open this window.
        if let unlockAcceptedUntil, Date() < unlockAcceptedUntil {
            return true
        }
        return false
    }

    private func handleConfig(_ payload: SitBreakBLEProtocol.ConfigPayload) {
        guard payload.command == SitBreakBLEProtocol.configCommand else { return }
        var next = settings
        next.stepTarget = min(500, max(1, payload.stepTarget))
        next.aptResetEnabled = payload.aptResetEnabled
        settings = next
        publish()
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
        let previousTitle = menuBarTitle
        let previousSymbol = menuSymbol
        let previousCountdown = countdownText
        phase = engine.phase
        tally = tallyStore.tally()
        dimProgress = engine.dimRampProgress(at: clock.now)
        if phase == .activeBreak {
            dimProgress = 1
        }
        if phase != .dimRamp && phase != .activeBreak {
            companionSteps = 0
        }
        reportedSteps = companionSteps
        refreshMenuBarFields()
        overlay.sync(
            phase: phase,
            dimProgress: dimProgress,
            skipHoldProgress: skipHoldProgress,
            settings: settings,
            skipHoldDuration: engine.timing.skipHoldDuration,
            liveSteps: companionSteps
        )
        peripheral.sync(status: statusPayload(at: Date()))
        notifyWatchIfBreakStarted()
        if menuBarTitle != previousTitle || menuSymbol != previousSymbol || countdownText != previousCountdown {
            onInterfaceChange?()
        }
    }

    /// While the sit is running and not paused, companions tick from one `startedAt`.
    /// That anchor is captured once per segment. Pausing or starting the break
    /// clears it and sends a frozen `remainingSeconds` instead.
    private func statusPayload(at wall: Date) -> SitBreakBLEProtocol.StatusPayload {
        let remaining = max(0, settings.sitDuration - engine.accumulatedActiveSit)
        let counting = !isPaused && (phase == .sitting || phase == .approachingLock)
        if counting {
            if advertisedStart == nil {
                advertisedStart = wall.addingTimeInterval(-engine.accumulatedActiveSit)
                advertisedRemaining = max(0, Int(remaining.rounded()))
            }
        } else {
            advertisedStart = nil
            advertisedRemaining = max(0, Int(remaining.rounded()))
        }
        return SitBreakBLEProtocol.StatusPayload(
            phase: phase,
            remainingSeconds: advertisedRemaining,
            paused: isPaused,
            stepTarget: settings.stepTarget,
            aptResetEnabled: settings.aptResetEnabled,
            liveSteps: companionSteps,
            startedAt: advertisedStart?.timeIntervalSince1970,
            sitDuration: settings.sitDuration
        )
    }

    private func refreshMenuBarFields() {
        let remaining = max(0, settings.sitDuration - engine.accumulatedActiveSit)
        countdownText = isBreakActive ? Self.format(0) : Self.format(remaining)
        if isPaused {
            menuBarTitle = "Paused"
            menuSymbol = "pause.fill"
            return
        }
        switch phase {
        case .dimRamp, .activeBreak:
            menuBarTitle = "Break"
            menuSymbol = "figure.walk"
        case .approachingLock:
            menuBarTitle = countdownText
            menuSymbol = "clock"
        case .skipped:
            menuBarTitle = countdownText
            menuSymbol = "forward.fill"
        case .idle, .sitting:
            menuBarTitle = countdownText
            menuSymbol = "timer"
        }
    }

    private func notifyWatchIfBreakStarted() {
        let isBreak = phase == .dimRamp || phase == .activeBreak
        if isBreak, lastNotifiedBreakPhase != phase {
            lastNotifiedBreakPhase = phase
            if phase == .dimRamp {
                notifier.notifyBreakStarted(stepTarget: settings.stepTarget)
            }
        }
        if !isBreak {
            if lastNotifiedBreakPhase != nil {
                notifier.clear()
            }
            lastNotifiedBreakPhase = nil
        }
    }

    private static let introDismissedKey = "sitbreak.mac.intro.dismissed"

    static func format(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval.rounded()))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
