import Foundation

/// Echo-suppression for a config write that has not come back in status yet.
/// A dropped link clears sit/hold echoes only; step and APT echoes stay until the Mac confirms.
public struct MacUnlockPendingConfig: Equatable, Sendable {
    public var stepTarget: Int?
    public var aptResetEnabled: Bool?
    public var sitMinutes: Int?
    public var holdForMicrophone: Bool?

    public init(
        stepTarget: Int? = nil,
        aptResetEnabled: Bool? = nil,
        sitMinutes: Int? = nil,
        holdForMicrophone: Bool? = nil
    ) {
        self.stepTarget = stepTarget
        self.aptResetEnabled = aptResetEnabled
        self.sitMinutes = sitMinutes
        self.holdForMicrophone = holdForMicrophone
    }

    public mutating func noteSent(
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

    public mutating func clearSitAndHoldEcho() {
        sitMinutes = nil
        holdForMicrophone = nil
    }

    public mutating func apply(_ payload: SitBreakBLEProtocol.StatusPayload) {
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

    public var shouldPublishStepTarget: Bool { stepTarget == nil }
    public var shouldPublishAPT: Bool { aptResetEnabled == nil }
    public var shouldPublishSitDuration: Bool { sitMinutes == nil }
    public var shouldPublishHoldForMicrophone: Bool { holdForMicrophone == nil }
}
