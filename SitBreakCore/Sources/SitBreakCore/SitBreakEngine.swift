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
    private var phaseStartedAt: Date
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
        self.phaseStartedAt = now
    }

    /// Seconds into the dim ramp, or `nil` if not ramping. Progress is `min(1, elapsed / dimRampDuration)`.
    public func dimRampElapsed(at now: Date? = nil) -> TimeInterval? {
        guard phase == .dimRamp else { return nil }
        return resolved(now).timeIntervalSince(phaseStartedAt)
    }

    public func dimRampProgress(at now: Date? = nil) -> Double {
        guard let elapsed = dimRampElapsed(at: now), timing.dimRampDuration > 0 else { return 0 }
        return min(1, elapsed / timing.dimRampDuration)
    }

    /// Active sit time remaining before the pause-aware window opens.
    public var secondsUntilApproaching: TimeInterval {
        max(0, settings.sitDuration - timing.approachingLead - accumulatedActiveSit)
    }

    /// Active sit time remaining before a forced trigger (sitDuration + grace).
    public var secondsUntilForcedTrigger: TimeInterval {
        max(0, settings.sitDuration + timing.graceCap - accumulatedActiveSit)
    }

    public func noteActivity(at date: Date? = nil) {
        let now = resolved(date)
        settle(upTo: now)
        currentIdle = 0
        isActivelySitting = true
        skipHoldStartedAt = nil

        switch phase {
        case .idle, .skipped:
            beginSitting(at: now)
        case .sitting, .approachingLock, .dimRamp, .activeBreak:
            break
        }
        applyRules(at: now)
    }

    /// The user is still in this sit. `idle` is HID idle and can start a break or reset the
    /// session, but wall time keeps counting until those rules fire. Reading at the desk
    /// does not freeze the countdown.
    public func notePresent(idle seconds: TimeInterval, at date: Date? = nil) {
        let now = resolved(date)
        isActivelySitting = true
        settle(upTo: now)
        currentIdle = max(0, seconds)
        skipHoldStartedAt = nil

        switch phase {
        case .idle, .skipped:
            beginSitting(at: now)
        case .sitting, .approachingLock, .dimRamp, .activeBreak:
            break
        }
        applyRules(at: now)
    }

    /// Report continuous input idle, e.g. from `CGEventSource.secondsSinceLastEventType`.
    public func noteIdle(seconds: TimeInterval, at date: Date? = nil) {
        let now = resolved(date)
        isActivelySitting = false
        settle(upTo: now)
        currentIdle = max(0, seconds)
        applyRules(at: now)
    }

    public func tick(now date: Date? = nil) {
        let now = resolved(date)
        settle(upTo: now)
        applyRules(at: now)
    }

    /// Start the skip hatch. Call `completeSkipHold()` after the UI hold finishes,
    /// or call `skip()` only after a 5-second hold (UI-enforced).
    public func beginSkipHold(at date: Date? = nil) {
        let now = resolved(date)
        guard phase == .dimRamp || phase == .activeBreak else { return }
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
        guard phase == .dimRamp || phase == .activeBreak else { return }
        lastOutcome = .skip
        skipHoldStartedAt = nil
        enter(.skipped, at: clock.now)
        isActivelySitting = false
        accumulatedActiveSit = 0
        currentIdle = 0
    }

    /// End the break because a companion cancelled. This is not a skip and not a hit.
    public func dismissBreak() {
        guard phase == .dimRamp || phase == .activeBreak else { return }
        lastOutcome = nil
        skipHoldStartedAt = nil
        enter(.idle, at: clock.now)
        isActivelySitting = false
        accumulatedActiveSit = 0
        currentIdle = 0
    }

    /// Successful Watch unlock (steps + optional APT). Counts as a hit.
    public func unlock() {
        guard phase == .dimRamp || phase == .activeBreak else { return }
        lastOutcome = .hit
        skipHoldStartedAt = nil
        enter(.idle, at: clock.now)
        isActivelySitting = false
        accumulatedActiveSit = 0
        currentIdle = 0
    }

    private func resolved(_ date: Date?) -> Date {
        date ?? clock.now
    }

    private func beginSitting(at now: Date) {
        accumulatedActiveSit = 0
        lastOutcome = nil
        isActivelySitting = true
        enter(.sitting, at: now)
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
        case .idle, .dimRamp, .activeBreak, .skipped:
            break
        }
    }

    private func applyRules(at now: Date) {
        switch phase {
        case .idle, .skipped:
            break
        case .sitting, .approachingLock:
            if currentIdle >= timing.naturalIdleReset {
                resetNaturally(at: now)
                return
            }

            if accumulatedActiveSit >= settings.sitDuration + timing.graceCap {
                startDimRamp(at: now)
                return
            }

            let approachingAt = settings.sitDuration - timing.approachingLead
            if accumulatedActiveSit >= approachingAt {
                if phase != .approachingLock {
                    enter(.approachingLock, at: now)
                }
                if currentIdle >= timing.idleTriggerMin {
                    startDimRamp(at: now)
                }
            }
        case .dimRamp:
            if now.timeIntervalSince(phaseStartedAt) >= timing.dimRampDuration {
                enter(.activeBreak, at: now)
            }
        case .activeBreak:
            break
        }
    }

    private func startDimRamp(at now: Date) {
        skipHoldStartedAt = nil
        currentIdle = 0
        isActivelySitting = false
        enter(.dimRamp, at: now)
    }

    private func resetNaturally(at now: Date) {
        accumulatedActiveSit = 0
        currentIdle = 0
        isActivelySitting = false
        lastOutcome = nil
        skipHoldStartedAt = nil
        enter(.idle, at: now)
    }

    private func enter(_ phase: SitBreakPhase, at now: Date) {
        self.phase = phase
        phaseStartedAt = now
    }
}
