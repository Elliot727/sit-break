/// Copy the phone and Watch share for Mac link, sit clock, and today's tally.
public enum CompanionMacLink {
    /// Shown during a walk so a dropped link does not look like the break ended.
    public static func label(phase: CompanionBreakPhase, connectionLabel: String) -> String {
        let inBreak = phase == .walking || phase == .aptReset || phase == .sending
        guard inBreak else { return connectionLabel }
        switch connectionLabel {
        case "Mac connected", "Unlock sent", "Connecting…", "Bluetooth off", "Bluetooth access denied", "Unlock not sent",
             CompanionPairingCopy.unpaired, CompanionPairingCopy.updateAll:
            return connectionLabel
        default:
            return "Mac disconnected. Still counting."
        }
    }

    public static func countdownText(from macStatus: String?) -> String {
        guard let macStatus else { return "—" }
        guard let time = macStatus.split(separator: " ").last, time.contains(":") else { return "—" }
        return String(time)
    }

    public static func todayLine(breaks: Int, steps: Int) -> String {
        let breakWord = breaks == 1 ? "break" : "breaks"
        let stepWord = steps == 1 ? "step" : "steps"
        return "\(breaks) \(breakWord) · \(steps) \(stepWord)"
    }
}
