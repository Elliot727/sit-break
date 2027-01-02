import CryptoKit
import Foundation
import SitBreakCore

struct CentralAuthSession: Sendable {
    var nonce: Data
    var replay: ReplayGuard
    var handshakePrivateRaw: Data?
    var pairingNonce: Data?
    var phonePublic: Data?
    var phoneNonce: Data?
    var sealedSecret: Data?
    var pairingDenied = false
}

struct PeripheralAuthState: Sendable {
    var macID: UUID
    var secret: Data
    var secretEpoch: UInt16
    var pairing = PairingSession()
    var centrals: [UUID: CentralAuthSession] = [:]

    mutating func apply(_ record: MacIdentityRecord) {
        macID = record.macID
        secret = record.secret
        secretEpoch = record.secretEpoch
        pairing.cancel()
        centrals.removeAll()
    }

    mutating func beginPairingWindow(now: Date) {
        pairing.begin(now: now)
        for id in centrals.keys {
            clearHandshake(id, keepSealed: true)
        }
    }

    /// Fresh nonce and empty replay window on every challenge read so a
    /// reconnect cannot replay old counters and a client that re-reads the
    /// challenge never reseals with a spent counter.
    mutating func rotateNonce(for central: UUID) -> Data {
        let nonce = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let existing = centrals[central]
        centrals[central] = CentralAuthSession(
            nonce: nonce,
            replay: ReplayGuard(),
            handshakePrivateRaw: existing?.handshakePrivateRaw,
            pairingNonce: existing?.pairingNonce,
            phonePublic: existing?.phonePublic,
            phoneNonce: existing?.phoneNonce,
            sealedSecret: existing?.sealedSecret,
            pairingDenied: existing?.pairingDenied ?? false
        )
        return nonce
    }

    mutating func drop(_ central: UUID) {
        _ = pairing.abort(central: central, now: Date())
        centrals.removeValue(forKey: central)
    }

    mutating func identity(now: Date) -> SitBreakIdentity {
        expirePairingIfNeeded(now: now)
        return SitBreakIdentity(
            protocolVersion: SitBreakBLEProtocol.protocolVersion,
            pairingMode: pairing.isListening,
            macID: macID,
            secretEpoch: secretEpoch
        )
    }

    mutating func presentation(now: Date) -> MacPairingPresentation {
        expirePairingIfNeeded(now: now)
        return MacPairingPresentation.from(pairing, now: now)
    }

    mutating func clearHandshake(_ central: UUID, keepSealed: Bool) {
        guard var session = centrals[central] else { return }
        session.handshakePrivateRaw = nil
        session.pairingNonce = nil
        session.phonePublic = nil
        session.phoneNonce = nil
        if !keepSealed {
            session.sealedSecret = nil
        }
        centrals[central] = session
    }

    mutating func markDenied(_ central: UUID) {
        guard var session = centrals[central] else { return }
        session.sealedSecret = nil
        session.phonePublic = nil
        session.phoneNonce = nil
        session.handshakePrivateRaw = nil
        session.pairingNonce = nil
        session.pairingDenied = true
        centrals[central] = session
    }

    mutating func expirePairingIfNeeded(now: Date) {
        let pending = pairing.pendingApproval
        let wasOpen = pairing.isListening
        if pairing.refresh(now: now) {
            return
        }
        guard wasOpen else { return }
        if let pending {
            markDenied(pending.central)
        }
        for id in centrals.keys where id != pending?.central {
            clearHandshake(id, keepSealed: true)
        }
    }
}
