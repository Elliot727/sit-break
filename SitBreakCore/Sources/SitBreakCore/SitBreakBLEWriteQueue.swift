import Foundation

/// One-at-a-time BLE writes with coalesced pending payloads.
///
/// CoreBluetooth `writeValue(..., type: .withResponse)` must not start another write
/// until the previous callback, a disconnect, or a timeout that drops the link.
/// A newer payload of the same command replaces `pending*` while a write is in flight.
/// Completing that older write must not clear the newer bytes.
public struct SitBreakBLEWriteQueue: Equatable, Sendable {
    public enum Command: Equatable, Sendable {
        case unlock
        case end
        case start
        case steps
        case config
    }

    /// How long to wait for `didWriteValueFor` before abandoning the in-flight write
    /// and cancelling the peripheral connection.
    public static let writeResponseTimeout: TimeInterval = 5

    public var pendingUnlock: Data?
    public var pendingEnd: Data?
    public var pendingStart: Data?
    public var pendingSteps: Data?
    public var pendingConfig: Data?
    public var inFlight: Command?
    public var inFlightPayload: Data?
    public var startAttempts = 0

    public init() {}

    public var hasPending: Bool {
        pendingUnlock != nil
            || pendingEnd != nil
            || pendingStart != nil
            || pendingSteps != nil
            || pendingConfig != nil
    }

    public var isWriting: Bool { inFlight != nil }

    public mutating func clearAll() {
        pendingUnlock = nil
        pendingEnd = nil
        pendingStart = nil
        pendingSteps = nil
        pendingConfig = nil
        startAttempts = 0
        abandonInFlight()
    }

    /// Drop the in-flight marker only. Pending bytes stay so reconnect can send them.
    public mutating func abandonInFlight() {
        inFlight = nil
        inFlightPayload = nil
    }

    public mutating func beginNext() -> (command: Command, payload: Data)? {
        guard inFlight == nil else { return nil }
        let next: (Command, Data)
        if let pendingUnlock {
            next = (.unlock, pendingUnlock)
        } else if let pendingEnd {
            next = (.end, pendingEnd)
        } else if let pendingStart {
            next = (.start, pendingStart)
        } else if let pendingSteps {
            next = (.steps, pendingSteps)
        } else if let pendingConfig {
            next = (.config, pendingConfig)
        } else {
            return nil
        }
        inFlight = next.0
        inFlightPayload = next.1
        return (next.0, next.1)
    }

    public enum Completion: Equatable, Sendable {
        /// No write was in flight (late callback after timeout or disconnect).
        case idle
        case unlockFailed
        case unlockSucceeded
        case succeeded(Command)
        case retry
    }

    public mutating func finish(failed: Bool) -> Completion {
        guard let command = inFlight else { return .idle }
        let sent = inFlightPayload
        abandonInFlight()
        if failed {
            switch command {
            case .unlock:
                return .unlockFailed
            case .steps:
                if pendingSteps == sent {
                    pendingSteps = nil
                }
                return .retry
            case .start, .end:
                startAttempts += 1
                if startAttempts >= 3 {
                    if command == .start { pendingStart = nil }
                    if command == .end { pendingEnd = nil }
                    startAttempts = 0
                }
                return .retry
            case .config:
                return .retry
            }
        }
        switch command {
        case .unlock:
            if pendingUnlock == sent {
                pendingUnlock = nil
            }
            startAttempts = 0
            return .unlockSucceeded
        case .end:
            pendingEnd = nil
            startAttempts = 0
            return .succeeded(.end)
        case .start:
            pendingStart = nil
            startAttempts = 0
            return .succeeded(.start)
        case .steps:
            if pendingSteps == sent {
                pendingSteps = nil
            }
            return .succeeded(.steps)
        case .config:
            if pendingConfig == sent {
                pendingConfig = nil
            }
            return .succeeded(.config)
        }
    }
}

/// Scan / connect timeout. Connecting used to be treated as success and never expired.
public enum SitBreakBLEScanTimeout {
    public enum Decision: Equatable, Sendable {
        case keepLink
        case sleepAfterPeek
        case giveUp
    }

    public static func decide(
        isConnected: Bool,
        isUnlocked: Bool,
        peekOnly: Bool,
        keepAliveEnabled: Bool
    ) -> Decision {
        if isConnected || isUnlocked {
            if peekOnly, isConnected, !keepAliveEnabled {
                return .sleepAfterPeek
            }
            return .keepLink
        }
        return .giveUp
    }
}
