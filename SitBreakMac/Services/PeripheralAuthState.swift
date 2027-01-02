import CryptoKit
import Foundation
import SitBreakCore

struct CentralAuthSession: Sendable {
    var nonce: Data
    var replay: ReplayGuard
    var handshakePrivateRaw: Data?
    var sealedSecret: Data?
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

    /// Fresh nonce and empty replay window on every challenge read so a
    /// reconnect cannot replay old counters and a client that re-reads the
    /// challenge never reseals with a spent counter.
    mutating func rotateNonce(for central: UUID) -> Data {
        let nonce = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        let handshake = centrals[central]?.handshakePrivateRaw
        centrals[central] = CentralAuthSession(
            nonce: nonce,
            replay: ReplayGuard(),
            handshakePrivateRaw: handshake,
            sealedSecret: nil
        )
        return nonce
    }

    mutating func drop(_ central: UUID) {
        centrals.removeValue(forKey: central)
    }

    func identity(now: Date) -> SitBreakIdentity {
        var pairing = pairing
        let listening = pairing.refresh(now: now)
        return SitBreakIdentity(
            protocolVersion: SitBreakBLEProtocol.protocolVersion,
            pairingMode: listening,
            macID: macID,
            secretEpoch: secretEpoch
        )
    }

    func presentation(now: Date) -> MacPairingPresentation {
        MacPairingPresentation.from(pairing, now: now)
    }
}
