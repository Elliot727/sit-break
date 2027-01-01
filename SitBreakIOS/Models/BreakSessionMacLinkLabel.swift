import SitBreakCore

/// Idle uses the live BLE caption. During a walk a drop must not look like the break ended.
enum BreakSessionMacLinkLabel {
    static func text(phase: CompanionBreakPhase, connectionLabel: String) -> String {
        CompanionMacLink.label(phase: phase, connectionLabel: connectionLabel)
    }
}
