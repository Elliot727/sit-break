import SitBreakCore

/// Idle uses the live BLE caption. During a walk a drop must not look like the break ended.
enum BreakSessionMacLinkLabel {
    static func text(phase: CompanionBreakPhase, connectionLabel: String) -> String {
        let inBreak = phase == .walking || phase == .aptReset || phase == .sending
        guard inBreak else { return connectionLabel }
        switch connectionLabel {
        case "Mac connected", "Unlock sent", "Connecting…", "Bluetooth off", "Bluetooth access denied", "Unlock not sent":
            return connectionLabel
        default:
            return "Mac disconnected. Still counting."
        }
    }
}
