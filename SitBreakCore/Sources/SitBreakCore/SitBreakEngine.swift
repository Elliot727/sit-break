import Foundation

/// Pause-aware sit timer and lock state machine.
///
/// Feed Mac input from `CGEventSource` via `noteActivity` / `noteIdle` / `tick`.
/// This type is AppKit-free. Drive it from the main thread; it is not internally synchronized.
///
/// Typical Mac loop:
/// 1. Poll `CGEventSource.secondsSinceLastEventType` a few times per second.
/// 2. If that value is near 0, call `noteActivity(at:)`; otherwise `noteIdle(seconds:at:)`.
/// 3. Call `tick(now:)` on the same cadence.
@MainActor
public final class SitBreakEngine {
    public private(set) var phase: SitBreakPhase = .idle
    public private(set) var lastOutcome: SitBreakOutcome?
    public private(set) var accumulatedActiveSit: TimeInterval = 0
    public private(set) var currentIdle: TimeInterval = 0

    public var settings: SitBreakSettings
    public var timing: SitBreakTiming

    private let clock: SitBreakClock
    private var lastTick: Date
    private var isActivelySitting = false
    private var skipHoldStartedAt: Date?

    public init(
        settings: SitBreakSettings = .default,
        timing: SitBreakTiming = .default,
        clock: SitBreakClock = SystemClock()
    ) {
        self.settings = settings
        self.timing = timing
        self.clock = clock
        let now = clock.now
        self.lastTick = now
    }

    /// Active sit time remaining before the pause-aware window opens.
    public var secondsUntilApproaching: TimeInterval {
        max(0, settings.sitDuration - timing.approachingLead - accumulatedActiveSit)
    }

    /// Active sit time remaining before a forced trigger (sitDuration + grace).
    public var secondsUntilForcedTrigger: TimeInterval {
        max(0, settings.sitDuration + timing.graceCap - accumulatedActiveSit)
    }

    /// True while the engine is adding wall time to `accumulatedActiveSit`.
    public var isCountingSit: Bool {
        isActivelySitting && (phase == .sitting || phase == .approachingLock)
    }

    /// True if this tick would enter `activeBreak`: the idle gap in the
    /// approaching window, grace lock, or sitting that crosses into approaching
    /// while already idle. Used by the Mac microphone hold.
    ///
    /// Lunch-length HID idle is not a desk pause: it waits for idle credit
    /// instead of locking, so a call hold is not armed over a reset.
    public func wouldStartBreak(adding dt: TimeInterval, idle: TimeInterval) -> Bool {
        guard phase == .sitting || phase == .approachingLock else { return false }
        if applyIdleCreditWouldReset(idle: idle) { return false }
        if phase == .approachingLock && idleShouldStartBreak(idle) {
            return true
        }
        let next = accumulatedActiveSit + dt
        if next >= settings.sitDuration + timing.graceCap {
            return !lunchIdleInProgress(idle)
        }
        let approachingAt = settings.sitDuration - timing.approachingLead
        return phase == .sitting && next >= approachingAt && idleShouldStartBreak(idle)
    }

    public func noteActivity(at date: Date? = nil) {
        let now = resolved(date)
        settle(upTo: now)
        currentIdle = 0
        isActivelySitting = true
        skipHoldStartedAt = nil

        switch phase {
        case .idle, .skipped:
            beginSitting()
        case .sitting, .approachingLock, .activeBreak:
            break
        }
        applyRules()
    }

    /// The user is still in this sit. `idle` is HID idle and can start a break in the
    /// last few minutes, but wall time keeps counting. Reading at the desk does not
    /// freeze or wipe the countdown. HID idle at `settings.idleCreditThreshold`
    /// still resets sitting so a long lunch is not a lock waiting at the desk.
    public func notePresent(idle seconds: TimeInterval, at date: Date? = nil) {
        let now = resolved(date)
        isActivelySitting = true
        settle(upTo: now)
        currentIdle = max(0, seconds)
        skipHoldStartedAt = nil

        switch phase {
        case .idle, .skipped:
            beginSitting()
        case .sitting, .approachingLock, .activeBreak:
            break
        }
        applyRules()
    }

    /// Report continuous input idle, e.g. from `CGEventSource.secondsSinceLastEventType`.
    public func noteIdle(seconds: TimeInterval, at date: Date? = nil) {
        let now = resolved(date)
        isActivelySitting = false
        settle(upTo: now)
        currentIdle = max(0, seconds)
        applyRules()
    }

    public func tick(now date: Date? = nil) {
        let now = resolved(date)
        settle(upTo: now)
        applyRules()
    }

    /// Start the skip hatch. Call `completeSkipHold()` after the UI hold finishes,
    /// or call `skip()` only after a 5-second hold (UI-enforced).
    public func beginSkipHold(at date: Date? = nil) {
        let now = resolved(date)
        guard phase == .activeBreak else { return }
        skipHoldStartedAt = now
    }

    /// Completes skip only if a hold has lasted `timing.skipHoldDuration`.
    @discardableResult
    public func completeSkipHold(at date: Date? = nil) -> Bool {
        let now = resolved(date)
        guard let start = skipHoldStartedAt else { return false }
        guard now.timeIntervalSince(start) + 0.001 >= timing.skipHoldDuration else { return false }
        skip()
        return true
    }

    public func cancelSkipHold() {
        skipHoldStartedAt = nil
    }

    /// Skip the current break. The Mac UI must call this only after a 5-second hold.
    public func skip() {
        guard phase == .activeBreak else { return }
        lastOutcome = .skip
        skipHoldStartedAt = nil
        enter(.skipped)
        isActivelySitting = false
        accumulatedActiveSit = 0
        currentIdle = 0
    }

    /// End the break because a companion cancelled. This is not a skip and not a hit.
    public func dismissBreak() {
        guard phase == .activeBreak else { return }
        lastOutcome = nil
        skipHoldStartedAt = nil
        enter(.idle)
        isActivelySitting = false
        accumulatedActiveSit = 0
        currentIdle = 0
    }

    /// Successful Watch unlock (steps + optional APT). Counts as a hit.
    public func unlock() {
        guard phase == .activeBreak else { return }
        lastOutcome = .hit
        skipHoldStartedAt = nil
        enter(.idle)
        isActivelySitting = false
        accumulatedActiveSit = 0
        currentIdle = 0
    }

    /// Fresh sit window after a long sleep/lock/session away. No-op during a break.
    public func resetSitTimer(at date: Date? = nil) {
        let now = resolved(date)
        settle(upTo: now)
        guard phase == .sitting || phase == .approachingLock else { return }
        skipHoldStartedAt = nil
        currentIdle = 0
        accumulatedActiveSit = 0
        isActivelySitting = true
        enter(.sitting)
    }

    private func resolved(_ date: Date?) -> Date {
        date ?? clock.now
    }

    /// Lunch-length HID idle resets sitting, including in the approaching window.
    /// An active overlay is left alone so unlock / skip keep working.
    @discardableResult
    private func applyIdleCredit() -> Bool {
        guard applyIdleCreditWouldReset(idle: currentIdle) else { return false }
        lastOutcome = nil
        skipHoldStartedAt = nil
        isActivelySitting = false
        accumulatedActiveSit = 0
        currentIdle = 0
        enter(.idle)
        return true
    }

    private func applyIdleCreditWouldReset(idle: TimeInterval) -> Bool {
        guard phase == .sitting || phase == .approachingLock else { return false }
        return IdleCreditPolicy(settings: settings).decision(idleSeconds: idle) == .reset
    }

    /// Five idle seconds at the desk starts a break. Minutes of no input is lunch
    /// in progress: do not treat it as that pause (it would lock before credit).
    private func idleShouldStartBreak(_ idle: TimeInterval) -> Bool {
        guard idle >= timing.idleTriggerMin else { return false }
        if max(0, settings.idleCreditThreshold) > 0 && idle > timing.idleTriggerMax {
            return false
        }
        return true
    }

    private func lunchIdleInProgress(_ idle: TimeInterval) -> Bool {
        let threshold = max(0, settings.idleCreditThreshold)
        return threshold > 0 && idle > timing.idleTriggerMax && idle < threshold
    }

    private func beginSitting() {
        accumulatedActiveSit = 0
        lastOutcome = nil
        isActivelySitting = true
        enter(.sitting)
    }

    private func settle(upTo now: Date) {
        let dt = now.timeIntervalSince(lastTick)
        lastTick = now
        guard dt > 0 else { return }

        switch phase {
        case .sitting, .approachingLock:
            if isActivelySitting {
                accumulatedActiveSit += dt
            }
        case .idle, .activeBreak, .skipped:
            break
        }
    }

    private func applyRules() {
        switch phase {
        case .idle, .skipped:
            break
        case .sitting, .approachingLock:
            if applyIdleCredit() { return }

            if accumulatedActiveSit >= settings.sitDuration + timing.graceCap
                && !lunchIdleInProgress(currentIdle) {
                startBreak()
                return
            }

            let approachingAt = settings.sitDuration - timing.approachingLead
            if accumulatedActiveSit >= approachingAt {
                if phase != .approachingLock {
                    enter(.approachingLock)
                }
                if idleShouldStartBreak(currentIdle) {
                    startBreak()
                }
            }
        case .activeBreak:
            break
        }
    }

    private func startBreak() {
        skipHoldStartedAt = nil
        currentIdle = 0
        isActivelySitting = false
        enter(.activeBreak)
    }

    private func enter(_ phase: SitBreakPhase) {
        self.phase = phase
    }
}
