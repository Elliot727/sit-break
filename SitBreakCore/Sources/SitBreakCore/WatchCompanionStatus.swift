import Foundation

/// WatchConnectivity session lifecycle, distinct from pairing and install flags.
public enum WatchConnectivityActivation: Equatable, Sendable {
    /// `activate()` is in flight, or the session went inactive while switching watches.
    case pending
    case activated
    /// The activate callback finished with a state other than `.activated`.
    case failed
}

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
        activation: WatchConnectivityActivation
    ) -> WatchCompanionStatus {
        guard isSupported else { return .unsupported }
        switch activation {
        case .pending:
            return .unknown
        case .failed:
            return .unsupported
        case .activated:
            guard isPaired else { return .unpaired }
            return isInstalled ? .installed : .notInstalled
        }
    }
}
