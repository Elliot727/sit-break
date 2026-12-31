import Foundation

/// WatchConnectivity pairing and watch-app install, for iPhone settings.
public enum WatchCompanionStatus: Equatable, Sendable {
    /// WatchConnectivity has not finished activating.
    case unknown
    /// This device cannot talk to Apple Watch.
    case unsupported
    /// No Apple Watch is paired with this iPhone.
    case unpaired
    /// A watch is paired, but Take a Lap is not on it.
    case notInstalled
    /// The watch app is on the paired Apple Watch.
    case installed

    public var settingsLabel: String {
        switch self {
        case .unknown: "Checking…"
        case .unsupported: "Unavailable"
        case .unpaired: "Not paired"
        case .notInstalled: "Not installed"
        case .installed: "Installed"
        }
    }

    /// Map live WatchConnectivity flags. `isInstalled` is only meaningful after activation
    /// and while a watch is paired; callers should still pass the raw API values.
    public static func resolve(
        isSupported: Bool,
        isPaired: Bool,
        isInstalled: Bool,
        isActivated: Bool
    ) -> WatchCompanionStatus {
        guard isSupported else { return .unsupported }
        guard isActivated else { return .unknown }
        guard isPaired else { return .unpaired }
        return isInstalled ? .installed : .notInstalled
    }
}
