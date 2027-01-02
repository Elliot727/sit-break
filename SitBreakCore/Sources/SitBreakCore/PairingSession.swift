import Foundation

/// Mac-side pairing window: commit/reveal, one Allow/Deny at a time.
public struct PairingSession: Equatable, Sendable {
    public static let window: TimeInterval = 120
    public static let maxAttempts = 5

    public enum Phase: Equatable, Sendable {
        case idle
        case listening(expiresAt: Date, failures: Int)
        case awaitingApproval(expiresAt: Date, failures: Int, central: UUID, sas: ShortAuthString)
    }

    public enum Outcome: Equatable, Sendable {
        case committed
        case awaitingApproval(ShortAuthString)
        case sealedAllowed
        case rejected
        case busy
        case expired
        case lockedOut
        case idle
        case denied
    }

    public var phase: Phase = .idle
    public private(set) var commitments: [UUID: Data] = [:]
    /// Centrals the Mac already showed an ephemeral offer to. Their commitment is frozen.
    public private(set) var offered: Set<UUID> = []
    public private(set) var approvedCentral: UUID?

    public init() {}

    public var isListening: Bool {
        switch phase {
        case .idle:
            return false
        case .listening, .awaitingApproval:
            return true
        }
    }

    public var pendingApproval: (central: UUID, sas: ShortAuthString)? {
        if case .awaitingApproval(_, _, let central, let sas) = phase {
            return (central, sas)
        }
        return nil
    }

    public var windowEnd: Date? {
        switch phase {
        case .idle:
            return nil
        case .listening(let expiresAt, _), .awaitingApproval(let expiresAt, _, _, _):
            return expiresAt
        }
    }

    public mutating func begin(now: Date) {
        phase = .listening(expiresAt: now.addingTimeInterval(Self.window), failures: 0)
        resetAttempts()
    }

    public mutating func cancel() {
        phase = .idle
        resetAttempts()
    }

    /// Drop an expired window. Returns true when pairing mode is still open.
    @discardableResult
    public mutating func refresh(now: Date) -> Bool {
        switch phase {
        case .idle:
            return false
        case .listening(let expiresAt, _), .awaitingApproval(let expiresAt, _, _, _):
            if now >= expiresAt {
                phase = .idle
                resetAttempts()
                return false
            }
            return true
        }
    }

    public func remainingSeconds(now: Date) -> Int {
        switch phase {
        case .idle:
            return 0
        case .listening(let expiresAt, _), .awaitingApproval(let expiresAt, _, _, _):
            return max(0, Int(expiresAt.timeIntervalSince(now).rounded(.down)))
        }
    }

    public mutating func noteCommit(central: UUID, commitment: Data, now: Date) -> Outcome {
        guard refresh(now: now) else { return .expired }
        switch phase {
        case .idle:
            return .idle
        case .awaitingApproval:
            return .busy
        case .listening(let expiresAt, let failures):
            if let existing = commitments[central] {
                if SecureCompare.equal(existing, commitment) {
                    return .committed
                }
                if offered.contains(central) {
                    return fail(expiresAt: expiresAt, failures: failures, wipe: false)
                }
                commitments[central] = commitment
                return .committed
            }
            commitments[central] = commitment
            return .committed
        }
    }

    /// Mac is about to send its ephemeral public key. Call only after a frozen commit.
    public mutating func noteMacOffered(central: UUID, now: Date) -> Bool {
        guard refresh(now: now) else { return false }
        guard commitments[central] != nil else { return false }
        if case .awaitingApproval(_, _, let pending, _) = phase, pending != central {
            return false
        }
        offered.insert(central)
        return true
    }

    public mutating func noteReveal(
        central: UUID,
        publicKey: Data,
        nonce: Data,
        sas: ShortAuthString,
        now: Date
    ) -> Outcome {
        guard refresh(now: now) else { return .expired }
        switch phase {
        case .idle:
            return .idle
        case .awaitingApproval:
            return .busy
        case .listening(let expiresAt, let failures):
            guard let commitment = commitments[central] else {
                return fail(expiresAt: expiresAt, failures: failures, wipe: false)
            }
            guard PairingCommitment.verify(commitment, publicKey: publicKey, nonce: nonce) else {
                return fail(expiresAt: expiresAt, failures: failures, wipe: false)
            }
            phase = .awaitingApproval(
                expiresAt: expiresAt,
                failures: failures,
                central: central,
                sas: sas
            )
            return .awaitingApproval(sas)
        }
    }

    public mutating func allow(central: UUID, now: Date) -> Outcome {
        guard refresh(now: now) else { return .expired }
        guard case .awaitingApproval(let expiresAt, let failures, let pending, _) = phase else {
            return .rejected
        }
        guard pending == central else { return .busy }
        approvedCentral = central
        forgetAttempt(central)
        phase = .listening(expiresAt: expiresAt, failures: failures)
        return .sealedAllowed
    }

    public mutating func deny(central: UUID, now: Date) -> Outcome {
        guard refresh(now: now) else { return .expired }
        guard case .awaitingApproval(let expiresAt, let failures, let pending, _) = phase else {
            return .rejected
        }
        guard pending == central else { return .busy }
        approvedCentral = nil
        _ = fail(expiresAt: expiresAt, failures: failures, wipe: true, central: central)
        return .denied
    }

    /// Disconnect or window close while this central is in the handshake.
    public mutating func abort(central: UUID, now: Date) -> Outcome {
        if !refresh(now: now) {
            forgetAttempt(central)
            return .expired
        }
        if case .awaitingApproval(_, _, let pending, _) = phase, pending == central {
            return deny(central: central, now: now)
        }
        forgetAttempt(central)
        return .idle
    }

    public func canSeal(_ central: UUID) -> Bool {
        approvedCentral == central
    }

    public mutating func takeApproval(_ central: UUID) -> Bool {
        guard approvedCentral == central else { return false }
        approvedCentral = nil
        return true
    }

    private mutating func fail(
        expiresAt: Date,
        failures: Int,
        wipe: Bool,
        central: UUID? = nil
    ) -> Outcome {
        let nextFailures = failures + 1
        approvedCentral = nil
        if nextFailures >= Self.maxAttempts {
            phase = .idle
            resetAttempts()
            return .lockedOut
        }
        if wipe, let central {
            forgetAttempt(central)
        }
        phase = .listening(expiresAt: expiresAt, failures: nextFailures)
        return .rejected
    }

    private mutating func forgetAttempt(_ central: UUID) {
        commitments.removeValue(forKey: central)
        offered.remove(central)
    }

    private mutating func resetAttempts() {
        commitments.removeAll()
        offered.removeAll()
        approvedCentral = nil
    }
}

public struct MacPairingPresentation: Equatable, Sendable {
    public var remainingSeconds: Int
    public var isPairing: Bool
    /// Six-digit check the Mac is showing. Nil until a phone or Watch is waiting for Allow.
    public var checkCode: String?

    public init(remainingSeconds: Int = 0, isPairing: Bool = false, checkCode: String? = nil) {
        self.remainingSeconds = remainingSeconds
        self.isPairing = isPairing
        self.checkCode = checkCode
    }

    public static func from(_ session: PairingSession, now: Date) -> MacPairingPresentation {
        var session = session
        let pairing = session.refresh(now: now)
        return MacPairingPresentation(
            remainingSeconds: session.remainingSeconds(now: now),
            isPairing: pairing,
            checkCode: session.pendingApproval?.sas.display
        )
    }
}
