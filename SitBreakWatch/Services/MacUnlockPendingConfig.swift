import SitBreakCore

/// Config values this Watch wrote but has not yet seen echoed in Mac status.
struct MacUnlockPendingConfig {
    var steps: Int?
    var apt: Bool?

    mutating func set(steps: Int, apt: Bool) {
        self.steps = steps
        self.apt = apt
    }

    mutating func acknowledge(_ payload: SitBreakBLEProtocol.StatusPayload) {
        if payload.stepTarget == steps {
            steps = nil
        }
        if payload.aptResetEnabled == apt {
            apt = nil
        }
    }

    func shouldApplyStepTarget(_ value: Int, current: Int?) -> Bool {
        steps == nil && current != value
    }

    func shouldApplyAPT(_ value: Bool, current: Bool?) -> Bool {
        apt == nil && current != value
    }
}
