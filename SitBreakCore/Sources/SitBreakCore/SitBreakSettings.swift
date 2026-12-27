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

    public static let `default` = SitBreakSettings()

    public init(
        sitDuration: TimeInterval = 30 * 60,
        stepTarget: Int = 150,
        aptResetEnabled: Bool = true,
        aptResetDuration: TimeInterval = 30
    ) {
        self.sitDuration = sitDuration
        self.stepTarget = stepTarget
        self.aptResetEnabled = aptResetEnabled
        self.aptResetDuration = aptResetDuration
    }

    public var sitDurationMinutes: Int {
        get { max(1, Int((sitDuration / 60).rounded())) }
        set { sitDuration = TimeInterval(max(1, newValue)) * 60 }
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
}

/// Pause-aware lock timing. Apps generally leave these at defaults.
public struct SitBreakTiming: Equatable, Sendable {
    /// Lead time before `sitDuration` when the engine waits for a brief idle gap.
    public var approachingLead: TimeInterval
    /// Minimum input-idle seconds in the approaching window to start the dim ramp.
    public var idleTriggerMin: TimeInterval
    /// Maximum idle seconds treated as a “good pause” (longer idle is a natural break).
    public var idleTriggerMax: TimeInterval
    /// Extra active-sit time before a lock is forced even if the user never pauses.
    public var graceCap: TimeInterval
    /// Continuous idle that counts as an already-taken break (auto-reset, no lock).
    public var naturalIdleReset: TimeInterval
    /// Dim/blur ramp before full lock.
    public var dimRampDuration: TimeInterval
    /// Skip hatch hold duration. The UI must hold this long before calling `skip()`.
    public var skipHoldDuration: TimeInterval

    public static let `default` = SitBreakTiming()

    public init(
        approachingLead: TimeInterval = 5 * 60,
        idleTriggerMin: TimeInterval = 5,
        idleTriggerMax: TimeInterval = 10,
        graceCap: TimeInterval = 3 * 60,
        naturalIdleReset: TimeInterval = 3 * 60,
        dimRampDuration: TimeInterval = 60,
        skipHoldDuration: TimeInterval = 5
    ) {
        self.approachingLead = approachingLead
        self.idleTriggerMin = idleTriggerMin
        self.idleTriggerMax = idleTriggerMax
        self.graceCap = graceCap
        self.naturalIdleReset = naturalIdleReset
        self.dimRampDuration = dimRampDuration
        self.skipHoldDuration = skipHoldDuration
    }
}
