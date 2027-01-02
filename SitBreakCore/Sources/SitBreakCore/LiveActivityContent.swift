import Foundation

/// Lock Screen copy and bar. ActivityKit wraps this on iPhone only.
public struct LiveActivityContent: Codable, Hashable, Sendable {
    public var title: String
    public var value: String
    public var caption: String
    /// Static fill, 0...1. The widget ignores this while `countsDown` has a range.
    public var progress: Double
    public var rangeStart: Date?
    public var rangeEnd: Date?
    /// The clock and the bar tick from `rangeStart` to `rangeEnd` without another update.
    public var countsDown: Bool
    public var symbol: String
    /// Who is counting this walk. Nil on older payloads and when the phone owns it.
    public var handoff: WalkHandoffIndicator? = nil

    public init(
        title: String,
        value: String,
        caption: String,
        progress: Double,
        rangeStart: Date? = nil,
        rangeEnd: Date? = nil,
        countsDown: Bool = false,
        symbol: String,
        handoff: WalkHandoffIndicator? = nil
    ) {
        self.title = title
        self.value = value
        self.caption = caption
        self.progress = progress
        self.rangeStart = rangeStart
        self.rangeEnd = rangeEnd
        self.countsDown = countsDown
        self.symbol = symbol
        self.handoff = handoff
    }
}

/// What the iPhone Live Activity should do with the current session.
public enum LiveActivityCommand: Equatable, Sendable {
    /// BLE has not said whether the Mac is sitting or idle. Do not end a restored activity.
    case keep
    case end
    case show(LiveActivityContent)
}

/// Inputs for `LiveActivityMapper`. No ActivityKit types, so tests run on every platform.
public struct LiveActivitySnapshot: Equatable, Sendable {
    public var phase: CompanionBreakPhase
    public var steps: Int
    public var stepTarget: Int
    public var aptSecondsRemaining: Int
    public var aptDuration: TimeInterval
    public var aptDeadline: Date?
    public var microphoneInUse: Bool
    public var macStatus: String?
    public var breakDueAt: Date?
    public var sitDuration: TimeInterval?
    public var sitMinutes: Int
    public var countdownText: String
    /// True after a GATT link or a status label. False on a cold or killed relaunch.
    public var macLinkKnown: Bool
    /// When false, the mapper always ends. Default on.
    public var showLiveActivity: Bool
    /// Who is counting while `phase` is walking. Ignored in other phases.
    public var walkOwner: WalkOwner?

    public init(
        phase: CompanionBreakPhase,
        steps: Int = 0,
        stepTarget: Int = 150,
        aptSecondsRemaining: Int = 0,
        aptDuration: TimeInterval = 30,
        aptDeadline: Date? = nil,
        microphoneInUse: Bool = false,
        macStatus: String? = nil,
        breakDueAt: Date? = nil,
        sitDuration: TimeInterval? = nil,
        sitMinutes: Int = 30,
        countdownText: String = "—",
        macLinkKnown: Bool,
        showLiveActivity: Bool = true,
        walkOwner: WalkOwner? = nil
    ) {
        self.phase = phase
        self.steps = steps
        self.stepTarget = stepTarget
        self.aptSecondsRemaining = aptSecondsRemaining
        self.aptDuration = aptDuration
        self.aptDeadline = aptDeadline
        self.microphoneInUse = microphoneInUse
        self.macStatus = macStatus
        self.breakDueAt = breakDueAt
        self.sitDuration = sitDuration
        self.sitMinutes = sitMinutes
        self.countdownText = countdownText
        self.macLinkKnown = macLinkKnown
        self.showLiveActivity = showLiveActivity
        self.walkOwner = walkOwner
    }
}
