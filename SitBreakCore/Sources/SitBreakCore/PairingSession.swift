import Foundation

/// Mac-side window during which a bonded companion may take the secret.
public struct PairingSession: Equatable, Sendable {
    public static let window: TimeInterval = 120
    public static let maxAttempts = 5

    public enum Phase: Equatable, Sendable {
        case idle
        case listening(expiresAt: Date, failures: Int)
    }

    public enum Verdict: Equatable, Sendable {
        case accepted
        case rejected
        case expired
        case lockedOut
        case idle
    }

    public var phase: Phase = .idle

    public init() {}

    public var isListening: Bool {
        if case .listening = phase { return true }
        return false
    }

    public mutating func begin(now: Date) {
        phase = .listening(expiresAt: now.addingTimeInterval(Self.window), failures: 0)
    }

    public mutating func cancel() {
        phase = .idle
    }

    /// Drop an expired window. Returns true when pairing mode is still open.
    @discardableResult
    public mutating func refresh(now: Date) -> Bool {
        switch phase {
        case .idle:
            return false
        case .listening(let expiresAt, _):
            if now >= expiresAt {
                phase = .idle
                return false
            }
            return true
        }
    }

    public func remainingSeconds(now: Date) -> Int {
        switch phase {
        case .idle:
            return 0
        case .listening(let expiresAt, _):
            return max(0, Int(expiresAt.timeIntervalSince(now).rounded(.down)))
        }
    }

    public mutating func submit(valid: Bool, now: Date) -> Verdict {
        guard refresh(now: now) else { return .expired }
        guard case .listening(let expiresAt, let failures) = phase else {
            return .idle
        }
        if failures >= Self.maxAttempts {
            phase = .idle
            return .lockedOut
        }
        if valid {
            phase = .idle
            return .accepted
        }
        let nextFailures = failures + 1
        if nextFailures >= Self.maxAttempts {
            phase = .idle
            return .lockedOut
        }
        phase = .listening(expiresAt: expiresAt, failures: nextFailures)
        return .rejected
    }
}

public struct MacPairingPresentation: Equatable, Sendable {
    public var remainingSeconds: Int
    public var isPairing: Bool

    public init(remainingSeconds: Int = 0, isPairing: Bool = false) {
        self.remainingSeconds = remainingSeconds
        self.isPairing = isPairing
    }

    public static func from(_ session: PairingSession, now: Date) -> MacPairingPresentation {
        var session = session
        let pairing = session.refresh(now: now)
        return MacPairingPresentation(
            remainingSeconds: session.remainingSeconds(now: now),
            isPairing: pairing
        )
    }
}
