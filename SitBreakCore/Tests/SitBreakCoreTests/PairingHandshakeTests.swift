import CryptoKit
import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct PairingHandshakeTests {
    private let macID = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
    private let nonce = Data(repeating: 3, count: 16)
    private let code = PairingCode(digits: "424242")!

    @Test func sealedSecretRoundTrips() throws {
        let mac = PairingHandshake.makePrivateKey()
        let phone = PairingHandshake.makePrivateKey()
        let secret = Data((0..<16).map { UInt8($0) })
        let confirm = try PairingHandshake.confirmTag(
            privateKey: phone,
            peerPublic: PairingHandshake.publicKey(mac),
            code: code,
            macID: macID,
            nonce: nonce
        )
        #expect(confirm.count == PairingHandshake.confirmLength)
        #expect(
            PairingHandshake.verifyConfirm(
                privateKey: mac,
                peerPublic: PairingHandshake.publicKey(phone),
                confirm: confirm,
                code: code,
                macID: macID,
                nonce: nonce
            )
        )
        let sealed = try PairingHandshake.sealSecret(
            secret,
            privateKey: mac,
            peerPublic: PairingHandshake.publicKey(phone),
            macID: macID,
            nonce: nonce
        )
        #expect(sealed != secret)
        let opened = try PairingHandshake.openSecret(
            sealed,
            privateKey: phone,
            peerPublic: PairingHandshake.publicKey(mac),
            macID: macID,
            nonce: nonce
        )
        #expect(opened == secret)
        let write = PairingProof.encodeWrite(
            phonePublicKey: PairingHandshake.publicKey(phone),
            confirm: confirm
        )
        #expect(write.count == PairingProof.writeLength)
        let decoded = try PairingProof.decodeWrite(write)
        #expect(decoded.phonePublicKey == PairingHandshake.publicKey(phone))
        #expect(try PairingProof.decodeOffer(PairingProof.encodeOffer(publicKey: PairingHandshake.publicKey(mac))) == PairingHandshake.publicKey(mac))
        #expect(try PairingProof.decodeSealed(PairingProof.encodeSealed(sealed)) == sealed)
        #expect(throws: SitBreakBLEProtocol.CodecError.malformed) {
            try PairingProof.decodeSealed(PairingProof.encodeFailure())
        }
    }

    @Test func wrongCodeFailsConfirm() throws {
        let mac = PairingHandshake.makePrivateKey()
        let phone = PairingHandshake.makePrivateKey()
        let confirm = try PairingHandshake.confirmTag(
            privateKey: phone,
            peerPublic: PairingHandshake.publicKey(mac),
            code: code,
            macID: macID,
            nonce: nonce
        )
        #expect(
            !PairingHandshake.verifyConfirm(
                privateKey: mac,
                peerPublic: PairingHandshake.publicKey(phone),
                confirm: confirm,
                code: PairingCode(digits: "111111")!,
                macID: macID,
                nonce: nonce
            )
        )
    }

    @Test func sniffedPublicValuesCannotOpenTheSecret() throws {
        let mac = PairingHandshake.makePrivateKey()
        let phone = PairingHandshake.makePrivateKey()
        let secret = Data(repeating: 9, count: 16)
        let sealed = try PairingHandshake.sealSecret(
            secret,
            privateKey: mac,
            peerPublic: PairingHandshake.publicKey(phone),
            macID: macID,
            nonce: nonce
        )
        let stranger = PairingHandshake.makePrivateKey()
        var opened = false
        do {
            _ = try PairingHandshake.openSecret(
                sealed,
                privateKey: stranger,
                peerPublic: PairingHandshake.publicKey(mac),
                macID: macID,
                nonce: nonce
            )
            opened = true
        } catch {
            opened = false
        }
        #expect(!opened)
    }

    @Test func queuedUnlockMustMatchPairedMac() {
        let credential = PairedMacCredential(macID: macID, secret: Data(repeating: 1, count: 16), secretEpoch: 1)
        #expect(credential.ownsQueuedUnlock(macID: macID))
        #expect(!credential.ownsQueuedUnlock(macID: UUID()))
        #expect(!credential.ownsQueuedUnlock(macID: nil))
    }
}
