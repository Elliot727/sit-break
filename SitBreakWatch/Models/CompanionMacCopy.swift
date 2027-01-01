import SitBreakCore

/// Watch copy derived from Mac link and tally. Views still read `BreakSessionModel`.
enum CompanionMacCopy {
    static func linkLabel(phase: CompanionBreakPhase, connectionLabel: String) -> String {
        CompanionMacLink.label(phase: phase, connectionLabel: connectionLabel)
    }

    static func countdownText(from macStatus: String?) -> String {
        CompanionMacLink.countdownText(from: macStatus)
    }

    static func todayLine(breaks: Int, steps: Int) -> String {
        CompanionMacLink.todayLine(breaks: breaks, steps: steps)
    }
}
