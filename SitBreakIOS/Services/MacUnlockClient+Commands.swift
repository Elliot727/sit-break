import Foundation
import SitBreakCore

extension MacUnlockClient {
    func keepAlive() {
        peekOnly = false
        keepAliveEnabled = true
        startCentralAndScan(timeout: 30)
    }

    func peekStatusWhileOpen() {
        if keepAliveEnabled {
            keepAlive()
            return
        }
        peekOnly = true
        didWriteUnlock = false
        clearQueuedUnlock()
        startCentralAndScan(timeout: 6)
    }

    func prepareForBreak() {
        peekOnly = false
        keepAliveEnabled = true
        didWriteUnlock = false
        pendingUnlocks.prepareForNewBreak(currentBreakID: currentMacBreakID)
        applyQueuedUnlockToWrites()
        persistQueuedUnlock()
        walkUnlock.attach(macPhase: remotePhase)
        startCentralAndScan(timeout: 20)
    }

    func sendUnlock(steps: Int, aptResetCompleted: Bool) {
        queueUnlock(steps: steps, aptResetCompleted: aptResetCompleted)
        peekOnly = false
        keepAliveEnabled = true
        flushPendingWrites()
    }

    func sendConfig(
        stepTarget: Int,
        aptResetEnabled: Bool,
        sitDurationMinutes: Int?,
        holdForMicrophone: Bool?,
        showLiveActivity: Bool?
    ) {
        configEcho.noteSent(
            stepTarget: stepTarget,
            aptResetEnabled: aptResetEnabled,
            sitDurationMinutes: sitDurationMinutes,
            holdForMicrophone: holdForMicrophone,
            showLiveActivity: showLiveActivity
        )
        // Optimistic remotes so a write callback or stale Mac status cannot
        // publish the previous values and flap last-change-wins.
        remoteStepTarget = stepTarget
        remoteAPTResetEnabled = aptResetEnabled
        if let sitDurationMinutes {
            remoteSitDuration = TimeInterval(sitDurationMinutes * 60)
        }
        if let holdForMicrophone {
            remoteHoldForMicrophone = holdForMicrophone
        }
        if let showLiveActivity {
            remoteShowLiveActivity = showLiveActivity
        }
        pendingConfig = SitBreakBLEProtocol.encodeConfig(
            .init(
                stepTarget: stepTarget,
                aptResetEnabled: aptResetEnabled,
                sitDurationMinutes: sitDurationMinutes,
                holdForMicrophone: holdForMicrophone,
                showLiveActivity: showLiveActivity
            )
        )
        flushPendingWrites()
    }

    func sendStartBreak() {
        writes.pendingEnd = nil
        writes.pendingStart = SitBreakBLEProtocol.encodeStart(.init())
        writes.startAttempts = 0
        flushPendingWrites()
    }

    func sendEndBreak() {
        writes.pendingStart = nil
        writes.pendingSteps = nil
        writes.pendingEnd = SitBreakBLEProtocol.encodeEnd()
        writes.startAttempts = 0
        flushPendingWrites()
    }

    func sendSteps(_ count: Int) {
        writes.pendingSteps = SitBreakBLEProtocol.encodeSteps(count)
        flushPendingWrites()
    }

    func sleep() {
        clearQueuedUnlock()
        writes.clearAll()
        writeTimeout.cancel()
        peekOnly = false
        keepAliveEnabled = false
        walkUnlock.detach()
        tearDownRadio()
        clearRemoteStatus()
        state = .idle
    }
}
