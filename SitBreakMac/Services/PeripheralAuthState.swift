import CryptoKit
import Foundation
import SitBreakCore

struct CentralAuthSession: Sendable {
    var nonce: Data
    var replay: ReplayGuard
    var wrappedSecret: Data?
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

    mutating func nonce(for central: UUID) -> Data {
        if let existing = centrals[central]?.nonce {
            return existing
        }
        let nonce = SymmetricKey(size: .bits128).withUnsafeBytes { Data($0) }
        centrals[central] = CentralAuthSession(nonce: nonce, replay: ReplayGuard(), wrappedSecret: nil)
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
