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

/// Live WatchConnectivity facts the phone uses to decide if the Watch can own a walk.
public struct WalkReachability: Equatable, Sendable {
    public var isPaired: Bool
    public var isWatchAppInstalled: Bool
    public var isReachable: Bool

    public init(isPaired: Bool = false, isWatchAppInstalled: Bool = false, isReachable: Bool = false) {
        self.isPaired = isPaired
        self.isWatchAppInstalled = isWatchAppInstalled
        self.isReachable = isReachable
    }

    public var watchCanOwn: Bool {
        isPaired && isWatchAppInstalled && isReachable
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

/// Pure ownership rules. One device counts; the other mirrors until a Watch drop.
public enum WalkOwnerPolicy {
    public static let handoverSilence: TimeInterval = 10

    /// First assignment when a break starts.
    /// On the Watch, the Watch itself owns unless a peer already declared otherwise.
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
        if let declaredOwner {
            return declaredOwner
        }
        return start(device: device, reachability: reachability)
    }

    /// Watch became reachable while a walk is already owned. Never steal from the phone.
    public static func watchAppeared(current: WalkOwner) -> WalkOwner {
        current
    }

    /// Phone takes over after the Watch is silent and unreachable while the Mac is still locked.
    /// Step count is not a gate: a Watch that drops during posture or unlock still needs a successor.
    public static func considerHandover(
        current: WalkOwner,
        watchReachable: Bool,
        silentFor: TimeInterval,
        macLocked: Bool,
        lastKnownSteps: Int,
        silenceLimit: TimeInterval = handoverSilence
    ) -> WalkOwnerDecision? {
        guard current == .watch else { return nil }
        guard !watchReachable else { return nil }
        guard macLocked, silentFor >= silenceLimit else { return nil }
        return WalkOwnerDecision(owner: .phone, carriedSteps: max(0, lastKnownSteps))
    }

    /// Peer-declared owner mid-walk. The phone never yields to the Watch after it already owns.
    public static func applyPeerOwner(current: WalkOwner, declared: WalkOwner) -> WalkOwner {
        if current == .phone {
            return .phone
        }
        return declared
    }
}
