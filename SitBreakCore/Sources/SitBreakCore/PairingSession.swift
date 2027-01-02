import Foundation

/// Mac-side pairing window: a code, an expiry, and a wrong-attempt counter.
public struct PairingSession: Equatable, Sendable {
    public static let window: TimeInterval = 120
    public static let maxAttempts = 5

    public enum Phase: Equatable, Sendable {
        case idle
        case listening(code: PairingCode, expiresAt: Date, failures: Int)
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

    public mutating func begin(code: PairingCode, now: Date) {
        phase = .listening(
            code: code,
            expiresAt: now.addingTimeInterval(Self.window),
            failures: 0
        )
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
        case .listening(_, let expiresAt, _):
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
        case .listening(_, let expiresAt, _):
            return max(0, Int(expiresAt.timeIntervalSince(now).rounded(.down)))
        }
    }

    public var displayedCode: PairingCode? {
        switch phase {
        case .idle:
            return nil
        case .listening(let code, _, _):
            return code
        }
    }

    public mutating func submit(
        proof: Data,
        nonce: Data,
        macID: UUID,
        now: Date
    ) -> Verdict {
        guard refresh(now: now) else { return .expired }
        guard case .listening(let code, let expiresAt, let failures) = phase else {
            return .idle
        }
        if failures >= Self.maxAttempts {
            return .lockedOut
        }
        if PairingProof.verify(proof: proof, code: code, macID: macID, nonce: nonce) {
            phase = .idle
            return .accepted
        }
        let nextFailures = failures + 1
        phase = .listening(code: code, expiresAt: expiresAt, failures: nextFailures)
        if nextFailures >= Self.maxAttempts {
            return .lockedOut
        }
        return .rejected
    }
}

public struct MacPairingPresentation: Equatable, Sendable {
    public var codeDisplay: String?
    public var remainingSeconds: Int
    public var isPairing: Bool

    public init(codeDisplay: String? = nil, remainingSeconds: Int = 0, isPairing: Bool = false) {
        self.codeDisplay = codeDisplay
        self.remainingSeconds = remainingSeconds
        self.isPairing = isPairing
    }

    public static func from(_ session: PairingSession, now: Date) -> MacPairingPresentation {
        var session = session
        let pairing = session.refresh(now: now)
        return MacPairingPresentation(
            codeDisplay: session.displayedCode?.display,
            remainingSeconds: session.remainingSeconds(now: now),
            isPairing: pairing
        )
    }
}
