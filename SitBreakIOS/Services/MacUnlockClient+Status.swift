import Foundation
import SitBreakCore

extension MacUnlockClient {
    func applyStatus(_ payload: SitBreakBLEProtocol.StatusPayload) {
        configEcho.apply(payload)
        if configEcho.shouldPublishStepTarget, remoteStepTarget != payload.stepTarget {
            remoteStepTarget = payload.stepTarget
        }
        if configEcho.shouldPublishAPT, remoteAPTResetEnabled != payload.aptResetEnabled {
            remoteAPTResetEnabled = payload.aptResetEnabled
        }
        if configEcho.shouldPublishSitDuration {
            remoteSitDuration = payload.sitDuration
        }
        if configEcho.shouldPublishHoldForMicrophone {
            remoteHoldForMicrophone = payload.holdForMicrophone
        } else {
            remoteHoldForMicrophone = nil
        }
        if configEcho.shouldPublishShowLiveActivity {
            remoteShowLiveActivity = payload.showLiveActivity
        } else {
            remoteShowLiveActivity = nil
        }
        remoteLiveSteps = payload.liveSteps
        remotePhase = SitBreakPhase(rawValue: payload.state) ?? .idle
        walkUnlock.noteStatus(breakID: payload.breakID, phase: remotePhase)
        let queued = pendingUnlocks
        pendingUnlocks.dropIfMacMoved(to: payload.breakID, phase: remotePhase)
        if pendingUnlocks != queued {
            applyQueuedUnlockToWrites()
            persistQueuedUnlock()
        }
        microphoneInUse = payload.microphoneInUse
        remoteStatus = payload
        let label = payload.companionLabel(at: Date())
        if macStatus != label {
            macStatus = label
        } else {
            onStateChanged?()
        }
        ensureLabelClock()
        let stateValue = payload.state
        let isBreak = stateValue == SitBreakPhase.activeBreak.rawValue
        if isBreak, lastAnnouncedBreakState != stateValue {
            lastAnnouncedBreakState = stateValue
            onBreakStarted?(stateValue)
        }
        if !isBreak {
            lastAnnouncedBreakState = nil
        }
    }

    func clearRemoteStatus() {
        remoteStatus = nil
        remoteLiveSteps = 0
        // Keep the last phase. A dropped link is not the Mac leaving the break.
        labelClock.stop()
        microphoneInUse = false
        macStatus = nil
        remoteStepTarget = nil
        remoteAPTResetEnabled = nil
        remoteSitDuration = nil
        remoteHoldForMicrophone = nil
        remoteShowLiveActivity = nil
        configEcho.clearSitAndHoldEcho()
        // A dropped link is not "we already handled this break."
        lastAnnouncedBreakState = nil
    }

    func ensureLabelClock() {
        labelClock.ensure(
            countsDown: { [weak self] in
                self?.remoteStatus?.countsDownLocally == true
            },
            label: { [weak self] in
                self?.remoteStatus?.companionLabel(at: Date())
            },
            setLabel: { [weak self] next in
                guard let self, self.macStatus != next else { return }
                self.macStatus = next
            }
        )
    }
}
