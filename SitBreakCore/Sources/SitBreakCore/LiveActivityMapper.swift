import Foundation

/// Sit / walk / posture / done copy for the iPhone Live Activity.
public enum LiveActivityMapper {
    public static func command(from snapshot: LiveActivitySnapshot, now: Date = Date()) -> LiveActivityCommand {
        guard snapshot.showLiveActivity else { return .end }
        switch snapshot.phase {
        case .walking:
            return .show(walking(snapshot))
        case .aptReset:
            return .show(posture(snapshot, now: now))
        case .sending:
            return .show(
                LiveActivityContent(
                    title: "Unlocking",
                    value: "\(snapshot.steps)",
                    caption: "steps walked",
                    progress: 1,
                    symbol: "lock.open"
                )
            )
        case .complete:
            return .show(
                LiveActivityContent(
                    title: "Done",
                    value: "\(snapshot.steps)",
                    caption: "steps walked",
                    progress: 1,
                    symbol: "checkmark"
                )
            )
        case .idle:
            return idle(snapshot, now: now)
        }
    }

    public static func seconds(fromClock text: String) -> Int? {
        let parts = text.split(separator: ":")
        guard parts.count == 2, let minutes = Int(parts[0]), let seconds = Int(parts[1]) else { return nil }
        return minutes * 60 + seconds
    }

    public static func breakCaption(remaining seconds: Int, now: Date) -> String {
        let date = now.addingTimeInterval(TimeInterval(seconds))
        let time = date.formatted(date: .omitted, time: .shortened)
        return "Break at \(time)"
    }

    private static func walking(_ snapshot: LiveActivitySnapshot) -> LiveActivityContent {
        let progress: Double
        if snapshot.stepTarget > 0 {
            progress = min(1, Double(snapshot.steps) / Double(snapshot.stepTarget))
        } else {
            progress = 0
        }
        let owner = snapshot.walkOwner ?? .phone
        return LiveActivityContent(
            title: "Walking",
            value: "\(snapshot.steps)",
            caption: "of \(snapshot.stepTarget) steps",
            progress: progress,
            symbol: "figure.walk",
            handoff: WalkHandoffPresentation.phoneBreak(owner)
        )
    }

    private static func posture(_ snapshot: LiveActivitySnapshot, now: Date) -> LiveActivityContent {
        let duration = snapshot.aptDuration
        let end = snapshot.aptDeadline ?? now.addingTimeInterval(duration)
        let start = end.addingTimeInterval(-duration)
        let remaining = duration > 0 ? min(1, max(0, end.timeIntervalSince(now) / duration)) : 0
        return LiveActivityContent(
            title: "Posture reset",
            value: "\(snapshot.aptSecondsRemaining)",
            caption: "seconds",
            progress: remaining,
            rangeStart: start,
            rangeEnd: end,
            countsDown: end > start,
            symbol: "figure.stand"
        )
    }

    private static func idle(_ snapshot: LiveActivitySnapshot, now: Date) -> LiveActivityCommand {
        let paused = snapshot.microphoneInUse || snapshot.macStatus?.hasPrefix("Paused") == true
        if let end = snapshot.breakDueAt, let duration = snapshot.sitDuration, duration > 0, !paused {
            let start = end.addingTimeInterval(-duration)
            let time = end.formatted(date: .omitted, time: .shortened)
            return .show(
                LiveActivityContent(
                    title: "Sitting",
                    value: "",
                    caption: "Break at \(time)",
                    progress: 1,
                    rangeStart: start,
                    rangeEnd: end,
                    countsDown: true,
                    symbol: "timer"
                )
            )
        }
        if let seconds = seconds(fromClock: snapshot.countdownText) {
            let total = max(1, snapshot.sitMinutes * 60)
            return .show(
                LiveActivityContent(
                    title: snapshot.microphoneInUse ? "On hold" : "Sitting",
                    value: snapshot.countdownText,
                    caption: paused ? "Paused" : breakCaption(remaining: seconds, now: now),
                    progress: min(1, Double(seconds) / Double(total)),
                    symbol: snapshot.microphoneInUse ? "mic.fill" : "timer"
                )
            )
        }
        // No sit clock. End only after the Mac has actually been heard from.
        return snapshot.macLinkKnown ? .end : .keep
    }
}
