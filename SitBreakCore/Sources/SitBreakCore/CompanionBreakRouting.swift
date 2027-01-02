import Foundation

/// What a phone or Watch should do with one WatchConnectivity event.
public enum CompanionLinkAction: Equatable, Sendable {
    case start
    case end
    case cancel
    case steps(Int)
}

/// Phone ↔ Watch break ids, including ids restored after a relaunch.
///
/// Local and peer ids share one number space so an `endBreak` can name the
/// walk that is actually open. Ids are issued from `BreakIdentity`, not from
/// a counter that restarts at 1.
public struct CompanionBreakRouting: Codable, Equatable, Sendable {
    public var lastIssuedID: Int
    /// Break id from the other device that this device is currently in.
    public var openPeerID: Int
    /// Highest break id that this device has already ended.
    public var closedPeerID: Int
    /// Due banner or in-progress walk this device will still honor a tap for.
    public var currentAlertID: Int
    /// True while this device is in the walk those ids name.
    public var walkActive: Bool

    public static let defaultsKey = "sitbreak.companionBreakRouting.v1"

    public init(
        lastIssuedID: Int = 0,
        openPeerID: Int = 0,
        closedPeerID: Int = 0,
        currentAlertID: Int = 0,
        walkActive: Bool = false
    ) {
        self.lastIssuedID = lastIssuedID
        self.openPeerID = openPeerID
        self.closedPeerID = closedPeerID
        self.currentAlertID = currentAlertID
        self.walkActive = walkActive
    }

    public static func load(from defaults: UserDefaults = .standard) -> CompanionBreakRouting {
        guard let data = defaults.data(forKey: defaultsKey),
              var decoded = try? JSONDecoder().decode(CompanionBreakRouting.self, from: data) else {
            return CompanionBreakRouting()
        }
        if decoded.closeOrphanWalk() {
            decoded.save(to: defaults)
        }
        return decoded
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
    }

    /// Id for a due banner. Reuses the open sit token so a tap matches the start.
    /// Leftover walk tokens are closed on `load` and when a tap is reconciled.
    public mutating func ensureAlertID(now: Date = Date()) -> Int {
        if currentAlertID > closedPeerID {
            return currentAlertID
        }
        return issueID(now: now)
    }

    /// Id shared with the other device when this device starts the walk.
    public mutating func markStarted(now: Date = Date()) -> Int {
        let id = ensureAlertID(now: now)
        walkActive = true
        return id
    }

    public mutating func markEnded(id: Int) {
        guard id > 0 else { return }
        if id > closedPeerID {
            closedPeerID = id
        }
        walkActive = false
        if currentAlertID > 0, currentAlertID <= closedPeerID {
            currentAlertID = 0
        }
        if openPeerID > 0, openPeerID <= closedPeerID {
            openPeerID = 0
        }
    }

    /// Sit cancelled or skipped. A leftover banner for this token must not start a walk.
    public mutating func invalidateAlert() {
        guard !walkActive else { return }
        if currentAlertID > 0 {
            markEnded(id: currentAlertID)
        }
    }

    /// Force-quit mid-walk never called `markEnded`. Close that token so a later sit cannot reuse it.
    @discardableResult
    public mutating func closeOrphanWalk() -> Bool {
        guard walkActive else { return false }
        let id = currentBreakID
        if id > 0 {
            markEnded(id: id)
        } else {
            walkActive = false
        }
        return true
    }

    public var currentBreakID: Int {
        max(lastIssuedID, openPeerID, currentAlertID)
    }

    public mutating func receive(event: String?, count: Int, breakID: Int) -> CompanionLinkAction? {
        guard breakID > 0 else { return nil }
        absorb(breakID)
        if event == "endBreak" {
            if breakID <= closedPeerID { return nil }
            if openPeerID > 0, breakID < openPeerID { return nil }
            markEnded(id: breakID)
            return .end
        }
        if event == "cancelBreak" {
            if breakID <= closedPeerID { return nil }
            if openPeerID > 0, breakID < openPeerID { return nil }
            markEnded(id: breakID)
            return .cancel
        }
        if breakID <= closedPeerID {
            return nil
        }
        switch event {
        case "startBreak":
            if breakID > openPeerID {
                openPeerID = breakID
            }
            currentAlertID = breakID
            walkActive = true
            return .start
        case "steps":
            return .steps(count)
        default:
            return nil
        }
    }

    /// Tapping a banner starts a walk only for the current due token or an in-progress Mac lock.
    public mutating func shouldHonorNotification(
        breakID: Int,
        delivered: Date,
        macPhase: SitBreakPhase,
        companionWalking: Bool = false,
        now: Date = Date(),
        staleLimit: TimeInterval = 15 * 60
    ) -> Bool {
        if macPhase != .activeBreak, walkActive, !companionWalking {
            closeOrphanWalk()
        }
        if macPhase == .activeBreak {
            return true
        }
        if now.timeIntervalSince(delivered) > staleLimit {
            return false
        }
        if breakID <= 0 {
            return false
        }
        if breakID <= closedPeerID {
            return false
        }
        if walkActive {
            return false
        }
        return breakID == currentAlertID || breakID == openPeerID
    }

    private mutating func issueID(now: Date) -> Int {
        let id = BreakIdentity.next(
            previous: max(lastIssuedID, openPeerID, closedPeerID, currentAlertID),
            now: now
        )
        lastIssuedID = id
        currentAlertID = id
        return id
    }

    private mutating func absorb(_ id: Int) {
        if id > lastIssuedID {
            lastIssuedID = id
        }
    }
}
