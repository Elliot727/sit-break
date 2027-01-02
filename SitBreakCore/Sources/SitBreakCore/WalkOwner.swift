import Foundation

/// Which companion is allowed to count steps and unlock the Mac for one break.
public enum WalkOwner: String, Codable, Equatable, Sendable {
    case phone
    case watch
}

/// The local hardware running this decision.
public enum WalkDevice: Equatable, Sendable {
    case phone
    case watch
}

/// WatchConnectivity pairing facts. Foreground `isReachable` is recorded but is
/// not used to decide who owns a walk — the Watch app is usually unreachable
/// with the wrist down.
public struct WalkReachability: Equatable, Sendable {
    public var isPaired: Bool
    public var isWatchAppInstalled: Bool
    public var isReachable: Bool

    public init(isPaired: Bool = false, isWatchAppInstalled: Bool = false, isReachable: Bool = false) {
        self.isPaired = isPaired
        self.isWatchAppInstalled = isWatchAppInstalled
        self.isReachable = isReachable
    }

    /// A paired Watch with Take a Lap can own the walk even if WCSession is not reachable.
    public var watchCanOwn: Bool {
        isPaired && isWatchAppInstalled
    }
}

/// Per-break ownership, including whether this walk already sent UNLOCK.
public struct WalkOwnerDecision: Equatable, Sendable {
    public var owner: WalkOwner
    public var carriedSteps: Int
    public var didSendUnlock: Bool

    public init(owner: WalkOwner, carriedSteps: Int = 0, didSendUnlock: Bool = false) {
        self.owner = owner
        self.carriedSteps = carriedSteps
        self.didSendUnlock = didSendUnlock
    }

    public func isCounting(on device: WalkDevice) -> Bool {
        switch (owner, device) {
        case (.watch, .watch), (.phone, .phone): true
        default: false
        }
    }

    public func shouldSendUnlock(on device: WalkDevice) -> Bool {
        isCounting(on: device) && !didSendUnlock
    }

    public func notingUnlockSent() -> WalkOwnerDecision {
        WalkOwnerDecision(owner: owner, carriedSteps: carriedSteps, didSendUnlock: true)
    }
}

/// Pure ownership rules. The Watch takes precedence whenever it exists or claims.
public enum WalkOwnerPolicy {
    public static let handoverSilence: TimeInterval = 10

    /// First assignment when a break starts.
    /// On the Watch, the Watch itself always claims. On the phone, a paired
    /// installed Watch owns even if `isReachable` is false.
    public static func start(device: WalkDevice, reachability: WalkReachability) -> WalkOwner {
        switch device {
        case .watch:
            return .watch
        case .phone:
            return reachability.watchCanOwn ? .watch : .phone
        }
    }

    public static func startFromPeer(
        device: WalkDevice,
        declaredOwner: WalkOwner?,
        reachability: WalkReachability
    ) -> WalkOwner {
        if device == .watch {
            return .watch
        }
        if declaredOwner == .watch {
            return .watch
        }
        return start(device: device, reachability: reachability)
    }

    /// A Watch that starts or joins the walk takes it. Phone-declared ownership never steals.
    public static func applyPeerOwner(current: WalkOwner, declared: WalkOwner) -> WalkOwner {
        if declared == .watch {
            return .watch
        }
        return current
    }

    /// Immediate Watch claim, carrying the last known total.
    public static func watchClaim(lastKnownSteps: Int) -> WalkOwnerDecision {
        WalkOwnerDecision(owner: .watch, carriedSteps: max(0, lastKnownSteps))
    }

    /// Phone takes over while the Mac is still locked when:
    /// - a paired installed Watch never claimed or sent progress within the
    ///   silence window (Watch off, dead, or app not running), or
    /// - there is no paired installed Watch and the Watch owner went silent.
    /// After a Watch claim or progress, later WatchConnectivity silence does
    /// not steal — the Watch still owns even if the phone is locked in a pocket.
    public static func considerHandover(
        current: WalkOwner,
        watchCanOwn: Bool = false,
        watchHasSignaled: Bool = false,
        silentFor: TimeInterval,
        macLocked: Bool,
        lastKnownSteps: Int,
        silenceLimit: TimeInterval = handoverSilence
    ) -> WalkOwnerDecision? {
        guard current == .watch else { return nil }
        guard macLocked, silentFor >= silenceLimit else { return nil }
        if watchCanOwn, watchHasSignaled { return nil }
        return WalkOwnerDecision(owner: .phone, carriedSteps: max(0, lastKnownSteps))
    }

    /// Watch takes over after the phone is silent while the Mac is still locked.
    public static func considerWatchTakeover(
        current: WalkOwner,
        silentFor: TimeInterval,
        macLocked: Bool,
        lastKnownSteps: Int,
        silenceLimit: TimeInterval = handoverSilence
    ) -> WalkOwnerDecision? {
        guard current == .phone else { return nil }
        guard macLocked, silentFor >= silenceLimit else { return nil }
        return WalkOwnerDecision(owner: .watch, carriedSteps: max(0, lastKnownSteps))
    }
}
