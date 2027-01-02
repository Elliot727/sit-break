import Foundation
import SitBreakCore

extension MacUnlockClient {
    func applyStatus(_ payload: SitBreakBLEProtocol.StatusPayload) {
        pendingConfig.acknowledge(payload)
        if pendingConfig.shouldApplyStepTarget(payload.stepTarget, current: remoteStepTarget) {
            remoteStepTarget = payload.stepTarget
        }
        if pendingConfig.shouldApplyAPT(payload.aptResetEnabled, current: remoteAPTResetEnabled) {
            remoteAPTResetEnabled = payload.aptResetEnabled
        }
        remoteLiveSteps = payload.liveSteps
        remotePhase = SitBreakPhase(rawValue: payload.state) ?? .idle
        walkUnlock.noteStatus(breakID: payload.breakID, phase: remotePhase)
        let queued = pendingUnlocks
        pendingUnlocks.dropIfMacMoved(to: payload.breakID, phase: remotePhase)
        pendingUnlocks.bindBreakID(walkUnlock.unlockBreakID)
        if pendingUnlocks != queued {
            pendingUnlock = pendingUnlocks.encoded
            flushPendingWrites()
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
        labelGeneration += 1
        labelTask?.cancel()
        labelTask = nil
        microphoneInUse = false
        macStatus = nil
        remoteStepTarget = nil
        remoteAPTResetEnabled = nil
        // A dropped link is not "we already handled this break."
        lastAnnouncedBreakState = nil
    }

    func ensureLabelClock() {
        guard remoteStatus?.countsDownLocally == true else {
            labelGeneration += 1
            labelTask?.cancel()
            labelTask = nil
            return
        }
        guard labelTask == nil else { return }
        labelGeneration += 1
        let generation = labelGeneration
        labelTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(MacUnlockLabelTick.delay()))
                guard let self, !Task.isCancelled, self.labelGeneration == generation else { return }
                guard self.remoteStatus?.countsDownLocally == true else { break }
                let label = self.remoteStatus?.companionLabel(at: Date())
                if let label, self.macStatus != label {
                    self.macStatus = label
                }
            }
            guard let self, self.labelGeneration == generation else { return }
            self.labelTask = nil
        }
    }
}
