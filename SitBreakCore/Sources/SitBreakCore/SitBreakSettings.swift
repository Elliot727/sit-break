import Foundation

/// User-facing timing and Watch verification settings.
/// Defaults match SitBreak v1: 30-minute sit windows, 150 steps, 30s APT reset.
public struct SitBreakSettings: Codable, Equatable, Sendable {
    /// Active sitting duration before a break is due. Default 30 minutes.
    public var sitDuration: TimeInterval
    /// Watch step count required to unlock. Default 150.
    public var stepTarget: Int
    /// When true, the Watch offers an anterior pelvic tilt reset after steps.
    public var aptResetEnabled: Bool
    /// Duration of the optional APT reset. Default 30 seconds.
    public var aptResetDuration: TimeInterval
    /// When true, the Mac holds a break that is about to start while another app is capturing the microphone.
    public var holdForMicrophone: Bool
    /// When true, the iPhone starts and updates a Live Activity. Default on.
    public var showLiveActivity: Bool
    /// HID idle this long credits a break and resets the sit timer. Default 10 minutes.
    public var idleCreditThreshold: TimeInterval

    public static let `default` = SitBreakSettings()

    public init(
        sitDuration: TimeInterval = 30 * 60,
        stepTarget: Int = 150,
        aptResetEnabled: Bool = true,
        aptResetDuration: TimeInterval = 30,
        holdForMicrophone: Bool = true,
        showLiveActivity: Bool = true,
        idleCreditThreshold: TimeInterval = 10 * 60
    ) {
        self.sitDuration = sitDuration
        self.stepTarget = stepTarget
        self.aptResetEnabled = aptResetEnabled
        self.aptResetDuration = aptResetDuration
        self.holdForMicrophone = holdForMicrophone
        self.showLiveActivity = showLiveActivity
        self.idleCreditThreshold = idleCreditThreshold
    }

    private enum CodingKeys: String, CodingKey {
        case sitDuration
        case stepTarget
        case aptResetEnabled
        case aptResetDuration
        case holdForMicrophone
        case showLiveActivity
        case idleCreditThreshold
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        sitDuration = try container.decode(TimeInterval.self, forKey: .sitDuration)
        stepTarget = try container.decode(Int.self, forKey: .stepTarget)
        aptResetEnabled = try container.decode(Bool.self, forKey: .aptResetEnabled)
        aptResetDuration = try container.decode(TimeInterval.self, forKey: .aptResetDuration)
        holdForMicrophone = try container.decodeIfPresent(Bool.self, forKey: .holdForMicrophone) ?? true
        showLiveActivity = try container.decodeIfPresent(Bool.self, forKey: .showLiveActivity) ?? true
        idleCreditThreshold = try container.decodeIfPresent(TimeInterval.self, forKey: .idleCreditThreshold) ?? 10 * 60
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(sitDuration, forKey: .sitDuration)
        try container.encode(stepTarget, forKey: .stepTarget)
        try container.encode(aptResetEnabled, forKey: .aptResetEnabled)
        try container.encode(aptResetDuration, forKey: .aptResetDuration)
        try container.encode(holdForMicrophone, forKey: .holdForMicrophone)
        try container.encode(showLiveActivity, forKey: .showLiveActivity)
        try container.encode(idleCreditThreshold, forKey: .idleCreditThreshold)
    }

    public var sitDurationMinutes: Int {
        get { max(1, Int((sitDuration / 60).rounded())) }
        set { sitDuration = TimeInterval(max(1, newValue)) * 60 }
    }

    public var idleCreditMinutes: Int {
        get { max(1, Int((idleCreditThreshold / 60).rounded())) }
        set { idleCreditThreshold = TimeInterval(max(1, newValue)) * 60 }
    }

    private static let defaultsKey = "sitbreak.settings.v1"

    public static func load(from defaults: UserDefaults = .standard) -> SitBreakSettings {
        guard let data = defaults.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(SitBreakSettings.self, from: data) else {
            return .default
        }
        return decoded
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
    }

    /// Companion CONFIG write. Step target is 1...500; sit length snaps to 15...60 by fives.
    public func applying(_ payload: SitBreakBLEProtocol.ConfigPayload) -> SitBreakSettings? {
        guard payload.command == SitBreakBLEProtocol.configCommand else { return nil }
        var next = self
        next.stepTarget = min(500, max(1, payload.stepTarget))
        next.aptResetEnabled = payload.aptResetEnabled
        if let hold = payload.holdForMicrophone {
            next.holdForMicrophone = hold
        }
        if let show = payload.showLiveActivity {
            next.showLiveActivity = show
        }
        if let minutes = payload.sitDurationMinutes {
            let clamped = min(60, max(15, minutes))
            let snapped = Int((Double(clamped) / 5).rounded()) * 5
            next.sitDurationMinutes = min(60, max(15, snapped))
        }
        return next
    }
}

/// Pause-aware lock timing. Apps generally leave these at defaults.
public struct SitBreakTiming: Equatable, Sendable {
    /// Lead time before `sitDuration` when the engine waits for a brief idle gap.
    public var approachingLead: TimeInterval
    /// Minimum input-idle seconds in the approaching window to start the break.
    public var idleTriggerMin: TimeInterval
    /// Longer HID idle is not a desk pause. Idle credit may reset instead of locking.
    public var idleTriggerMax: TimeInterval
    /// Extra active-sit time before a lock is forced even if the user never pauses.
    public var graceCap: TimeInterval
    /// Skip hatch hold duration. The UI must hold this long before calling `skip()`.
    public var skipHoldDuration: TimeInterval

    public static let `default` = SitBreakTiming()

    public init(
        approachingLead: TimeInterval = 5 * 60,
        idleTriggerMin: TimeInterval = 5,
        idleTriggerMax: TimeInterval = 10,
        graceCap: TimeInterval = 3 * 60,
        skipHoldDuration: TimeInterval = 5
    ) {
        self.approachingLead = approachingLead
        self.idleTriggerMin = idleTriggerMin
        self.idleTriggerMax = idleTriggerMax
        self.graceCap = graceCap
        self.skipHoldDuration = skipHoldDuration
    }
}
