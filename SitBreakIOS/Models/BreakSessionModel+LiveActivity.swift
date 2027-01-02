import SitBreakCore

extension BreakSessionModel {
    func refreshLiveActivity() {
        PhoneLiveActivity.sync(LiveActivityMapper.command(from: liveActivitySnapshot()))
    }

    func liveActivitySnapshot() -> LiveActivitySnapshot {
        LiveActivitySnapshot(
            phase: phase,
            steps: steps,
            stepTarget: settings.stepTarget,
            aptSecondsRemaining: aptSecondsRemaining,
            aptDuration: settings.aptResetDuration,
            aptDeadline: aptDeadline,
            microphoneInUse: microphoneInUse,
            macStatus: macStatus,
            breakDueAt: ble.breakDueAt,
            sitDuration: ble.remoteSitDuration,
            sitMinutes: settings.sitDurationMinutes,
            countdownText: countdownText,
            macLinkKnown: isConnected || macStatus != nil,
            showLiveActivity: settings.showLiveActivity,
            walkOwner: phase == .walking ? walkOwner : nil
        )
    }
}
