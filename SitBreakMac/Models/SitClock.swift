import Foundation
import SitBreakCore

/// Wall time, HID idle, and microphone hold for the Mac sit timer.
/// Main-actor because it calls `IdleMeasuring` and `MicrophoneInputChecking`.
@MainActor
struct SitClock {
    var lastWall = Date()
    var resumeWall: Date?
    var lastMicrophonePoll: Date?
    /// True while another app capturing the microphone is holding a break that was about to start.
    var microphoneHold = false
    /// Set when Resume is pressed during a call. Cleared once that capture stops.
    var suppressMicrophoneUntilClear = false

    mutating func markFrameStart() {
        lastWall = Date()
    }

    /// Advance the engine clock unless Pause or a microphone hold is in effect.
    mutating func advance(
        manualPaused: Bool,
        settings: SitBreakSettings,
        engine: SitBreakEngine,
        clock: ManualClock,
        idleMonitor: any IdleMeasuring,
        microphone: any MicrophoneInputChecking
    ) {
        let wall = Date()
        let dt = max(0, wall.timeIntervalSince(lastWall))
        lastWall = wall
        if !manualPaused {
            refreshMicrophoneHold(
                wall: wall,
                dt: dt,
                idle: cappedIdle(at: wall, idleMonitor: idleMonitor),
                settings: settings,
                engine: engine,
                microphone: microphone
            )
        }
        // Leave the manual clock where it is while paused. Moving it and ticking
        // later would add the whole hold, and the engine would lock immediately.
        if !manualPaused && !microphoneHold {
            clock.advance(dt)
            let idle = cappedIdle(at: wall, idleMonitor: idleMonitor)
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
    }

    /// HID idle, capped so time spent paused or on a call is not the 5-second lock pause.
    func cappedIdle(at wall: Date, idleMonitor: any IdleMeasuring) -> TimeInterval {
        var idle = idleMonitor.idleSeconds(now: wall)
        if let resumeWall {
            idle = min(idle, wall.timeIntervalSince(resumeWall))
        }
        return idle
    }

    /// A break starts on the 5-second pause in the last few minutes, on the grace lock,
    /// or on the tick that enters that window already idle.
    func breakWouldStart(adding dt: TimeInterval, idle: TimeInterval, engine: SitBreakEngine) -> Bool {
        let phaseNow = engine.phase
        guard phaseNow == .sitting || phaseNow == .approachingLock else { return false }
        if phaseNow == .approachingLock && idle >= engine.timing.idleTriggerMin {
            return true
        }
        let next = engine.accumulatedActiveSit + dt
        if next >= engine.settings.sitDuration + engine.timing.graceCap {
            return true
        }
        let approachingAt = engine.settings.sitDuration - engine.timing.approachingLead
        return phaseNow == .sitting && next >= approachingAt && idle >= engine.timing.idleTriggerMin
    }

    mutating func clearHoldsForForcedBreak() {
        microphoneHold = false
        suppressMicrophoneUntilClear = false
    }

    mutating func resumeFromPauseOrHold(phase: SitBreakPhase, engine: SitBreakEngine, clock: ManualClock, microphone: any MicrophoneInputChecking) {
        microphoneHold = false
        // Resume during a call should run. The next capture can hold again.
        let micInUse = microphone.inputIsRunning()
        suppressMicrophoneUntilClear = micInUse
        lastMicrophonePoll = Date()
        lastWall = Date()
        resumeWall = Date()
        if phase == .sitting || phase == .approachingLock {
            engine.noteActivity(at: clock.now)
        }
    }

    mutating func releaseMicrophoneHold(phase: SitBreakPhase, engine: SitBreakEngine, clock: ManualClock) {
        suppressMicrophoneUntilClear = false
        guard microphoneHold else { return }
        microphoneHold = false
        lastWall = Date()
        resumeWall = Date()
        if phase == .sitting || phase == .approachingLock {
            engine.noteActivity(at: clock.now)
        }
    }

    /// Check once when a break is about to start, then every few seconds while it is held.
    mutating func refreshMicrophoneHold(
        wall: Date,
        dt: TimeInterval,
        idle: TimeInterval,
        settings: SitBreakSettings,
        engine: SitBreakEngine,
        microphone: any MicrophoneInputChecking
    ) {
        guard settings.holdForMicrophone else { return }
        let aboutToStart = breakWouldStart(adding: dt, idle: idle, engine: engine)
        guard microphoneHold || suppressMicrophoneUntilClear || aboutToStart else { return }
        if let lastMicrophonePoll, wall.timeIntervalSince(lastMicrophonePoll) < MicrophoneMonitor.pollInterval {
            return
        }
        lastMicrophonePoll = wall
        let running = microphone.inputIsRunning()
        if !running {
            suppressMicrophoneUntilClear = false
        }
        let wasHolding = microphoneHold
        if suppressMicrophoneUntilClear {
            microphoneHold = false
        } else if aboutToStart || wasHolding {
            microphoneHold = running
        }
        if wasHolding && !microphoneHold {
            resumeWall = wall
        }
    }
}
