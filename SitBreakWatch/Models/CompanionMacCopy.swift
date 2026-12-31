import SitBreakCore

/// Watch copy derived from Mac link and tally. Views still read `BreakSessionModel`.
enum CompanionMacCopy {
    /// Shown during a break so a dropped link does not look like the walk stopped.
    static func linkLabel(phase: CompanionBreakPhase, connectionLabel: String) -> String {
        let inBreak = phase == .walking || phase == .aptReset || phase == .sending
        guard inBreak else { return connectionLabel }
        switch connectionLabel {
        case "Mac connected", "Unlock sent", "Connecting…", "Bluetooth off", "Bluetooth access denied", "Unlock not sent":
            return connectionLabel
        default:
            return "Mac disconnected. Still counting."
        }
    }

    static func countdownText(from macStatus: String?) -> String {
        guard let macStatus else { return "—" }
        guard let time = macStatus.split(separator: " ").last, time.contains(":") else { return "—" }
        return String(time)
    }

    static func todayLine(breaks: Int, steps: Int) -> String {
        let breakWord = breaks == 1 ? "break" : "breaks"
        let stepWord = steps == 1 ? "step" : "steps"
        return "\(breaks) \(breakWord) · \(steps) \(stepWord)"
    }
}
