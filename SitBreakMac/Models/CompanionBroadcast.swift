import Foundation
import SitBreakCore

/// Companion BLE status, unlock/config writes, and break-started notify.
/// Main-actor because it calls `BreakNotifying`.
@MainActor
struct CompanionBroadcast {
    /// Wall-clock start of the current sit, set once. Rewriting it makes companions
    /// jump the countdown backward.
    var advertisedStart: Date?
    var advertisedRemaining = 0
    /// Highest step count reported by a companion during the current break.
    var companionSteps = 0
    var unlockGate = BreakUnlockGate()
    var lastEnginePhase: SitBreakPhase = .idle
    var lastNotifiedBreakPhase: SitBreakPhase?

    enum UnlockResult {
        case rejected
        case unlocked
        case acknowledged
    }

    mutating func handleUnlock(
        _ payload: SitBreakBLEProtocol.UnlockPayload,
        engine: SitBreakEngine,
        stepTarget: Int
    ) -> UnlockResult {
        let now = Date()
        guard unlockGate.accepts(payload, phase: engine.phase, stepTarget: stepTarget, now: now) else {
            return .rejected
        }
        if engine.phase == .activeBreak {
            // Posture Skip sends aptResetCompleted false and still unlocks. The Mac
            // skip hold is the only path that records a skip.
            engine.unlock()
            unlockGate.noteAccepted(now: now)
            return .unlocked
        }
        // The other phone or Watch finished the same break. Accept the write so
        // that device can leave the retry screen. A skip does not open this window.
        return .acknowledged
    }

    func applying(_ payload: SitBreakBLEProtocol.ConfigPayload, to settings: SitBreakSettings) -> SitBreakSettings? {
        guard payload.command == SitBreakBLEProtocol.configCommand else { return nil }
        var next = settings
        next.stepTarget = min(500, max(1, payload.stepTarget))
        next.aptResetEnabled = payload.aptResetEnabled
        if let hold = payload.holdForMicrophone {
            next.holdForMicrophone = hold
        }
        if let minutes = payload.sitDurationMinutes {
            let clamped = min(60, max(15, minutes))
            let snapped = Int((Double(clamped) / 5).rounded()) * 5
            next.sitDurationMinutes = min(60, max(15, snapped))
        }
        return next
    }

    mutating func adoptCompanionSteps(_ count: Int) -> Bool {
        let next = min(50_000, max(0, count))
        guard next > companionSteps else { return false }
        companionSteps = next
        return true
    }

    mutating func resetStepsUnlessBreak(_ phase: SitBreakPhase) {
        if phase != .activeBreak {
            companionSteps = 0
        }
    }

    mutating func adoptEnginePhase(_ nextPhase: SitBreakPhase) {
        if nextPhase == .activeBreak, lastEnginePhase != .activeBreak {
            unlockGate.enterActiveBreak(now: Date())
        }
        lastEnginePhase = nextPhase
    }

    /// While the sit is running and not paused, companions tick from one `startedAt`.
    /// That anchor is captured once per segment. Pausing or starting the break
    /// clears it and sends a frozen `remainingSeconds` instead.
    mutating func statusPayload(
        at wall: Date,
        phase: SitBreakPhase,
        remaining: TimeInterval,
        accumulatedActiveSit: TimeInterval,
        isPaused: Bool,
        microphoneHold: Bool,
        settings: SitBreakSettings
    ) -> SitBreakBLEProtocol.StatusPayload {
        let counting = !isPaused && (phase == .sitting || phase == .approachingLock)
        if counting {
            if advertisedStart == nil {
                advertisedStart = wall.addingTimeInterval(-accumulatedActiveSit)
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
            microphoneInUse: microphoneHold,
            holdForMicrophone: settings.holdForMicrophone,
            stepTarget: settings.stepTarget,
            aptResetEnabled: settings.aptResetEnabled,
            liveSteps: companionSteps,
            startedAt: advertisedStart?.timeIntervalSince1970,
            sitDuration: settings.sitDuration,
            breakID: unlockGate.currentBreakID
        )
    }

    mutating func notifyWatchIfBreakStarted(
        phase: SitBreakPhase,
        stepTarget: Int,
        notifier: any BreakNotifying
    ) {
        let isBreak = phase == .activeBreak
        if isBreak, lastNotifiedBreakPhase != phase {
            lastNotifiedBreakPhase = phase
            notifier.notifyBreakStarted(stepTarget: stepTarget, breakID: Int(unlockGate.currentBreakID))
        }
        if !isBreak {
            if lastNotifiedBreakPhase != nil {
                notifier.clear()
            }
            lastNotifiedBreakPhase = nil
        }
    }
}
