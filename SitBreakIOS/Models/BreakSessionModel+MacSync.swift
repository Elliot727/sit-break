import Foundation
import SitBreakCore

extension BreakSessionModel {
    func pushSettings() {
        settings.save()
        ble.sendConfig(
            stepTarget: settings.stepTarget,
            aptResetEnabled: settings.aptResetEnabled,
            sitDurationMinutes: settings.sitDurationMinutes,
            holdForMicrophone: settings.holdForMicrophone,
            showLiveActivity: settings.showLiveActivity
        )
    }

    func syncBLE() {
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
        if let show = ble.remoteShowLiveActivity, show != settings.showLiveActivity {
            settings.showLiveActivity = show
            settings.save()
        }
        if phase == .walking, ble.remoteLiveSteps > steps {
            lastWatchProgressAt = Date()
            adoptSteps(ble.remoteLiveSteps)
        }
        let linked = ble.isConnected
        if phase == .walking, linked, !wasLinked, isCountingWalk {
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

    func handleMacPhase(_ macPhase: SitBreakPhase) {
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
            if phase == .sending || !isCountingWalk {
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

    func handleMacBreakStarted() {
        let alreadyWalking = phase == .walking || phase == .aptReset || phase == .sending
        startBreak(fromRemote: true)
        guard !alreadyWalking else { return }
        performAlert(alertPlan.breakStarted(stepTarget: settings.stepTarget))
        companion?.pingStartBreak()
    }
}
