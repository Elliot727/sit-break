import Foundation
import SitBreakCore

/// Echo-suppression for a config write that has not come back in status yet.
/// A dropped link clears sit/hold echoes only; step and APT echoes stay until the Mac confirms.
struct MacUnlockPendingConfig {
    var stepTarget: Int?
    var aptResetEnabled: Bool?
    var sitMinutes: Int?
    var holdForMicrophone: Bool?

    mutating func noteSent(
        stepTarget: Int,
        aptResetEnabled: Bool,
        sitDurationMinutes: Int?,
        holdForMicrophone: Bool?
    ) {
        self.stepTarget = stepTarget
        self.aptResetEnabled = aptResetEnabled
        sitMinutes = sitDurationMinutes
        self.holdForMicrophone = holdForMicrophone
    }

    mutating func clearSitAndHoldEcho() {
        sitMinutes = nil
        holdForMicrophone = nil
    }

    mutating func apply(_ payload: SitBreakBLEProtocol.StatusPayload) {
        if payload.stepTarget == stepTarget {
            stepTarget = nil
        }
        if payload.aptResetEnabled == aptResetEnabled {
            aptResetEnabled = nil
        }
        let sitMinutesRounded = Int((payload.sitDuration / 60).rounded())
        if sitMinutesRounded == sitMinutes {
            sitMinutes = nil
        }
        if payload.holdForMicrophone == holdForMicrophone {
            holdForMicrophone = nil
        }
    }

    var shouldPublishStepTarget: Bool { stepTarget == nil }
    var shouldPublishAPT: Bool { aptResetEnabled == nil }

    var shouldPublishSitDuration: Bool { sitMinutes == nil }
    var shouldPublishHoldForMicrophone: Bool { holdForMicrophone == nil }
}
