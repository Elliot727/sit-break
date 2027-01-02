import CryptoKit
import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct PairingHandshakeTests {
    private let macID = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
    private let macNonce = Data(repeating: 3, count: 16)
    private let phoneNonce = Data(repeating: 4, count: 16)

    @Test func sasMatchesOnBothSides() {
        let mac = PairingHandshake.makePrivateKey()
        let phone = PairingHandshake.makePrivateKey()
        let macPublic = PairingHandshake.publicKey(mac)
        let phonePublic = PairingHandshake.publicKey(phone)
        let macSAS = ShortAuthString.make(
            macID: macID,
            macPublic: macPublic,
            phonePublic: phonePublic,
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
        let phoneSAS = ShortAuthString.make(
            macID: macID,
            macPublic: macPublic,
            phonePublic: phonePublic,
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
        #expect(macSAS == phoneSAS)
        #expect(macSAS.digits.count == 6)
        #expect(macSAS.display.count == 7)
        #expect(macSAS.display.contains(" "))
    }

    @Test func sasCoversTheFullTranscript() {
        let mac = PairingHandshake.makePrivateKey()
        let phone = PairingHandshake.makePrivateKey()
        let macPublic = PairingHandshake.publicKey(mac)
        let phonePublic = PairingHandshake.publicKey(phone)
        let base = ShortAuthString.make(
            macID: macID,
            macPublic: macPublic,
            phonePublic: phonePublic,
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
        #expect(
            base
                != ShortAuthString.make(
                    macID: UUID(),
                    macPublic: macPublic,
                    phonePublic: phonePublic,
                    macNonce: macNonce,
                    phoneNonce: phoneNonce
                )
        )
        #expect(
            base
                != ShortAuthString.make(
                    macID: macID,
                    macPublic: PairingHandshake.publicKey(PairingHandshake.makePrivateKey()),
                    phonePublic: phonePublic,
                    macNonce: macNonce,
                    phoneNonce: phoneNonce
                )
        )
        #expect(
            base
                != ShortAuthString.make(
                    macID: macID,
                    macPublic: macPublic,
                    phonePublic: PairingHandshake.publicKey(PairingHandshake.makePrivateKey()),
                    macNonce: macNonce,
                    phoneNonce: phoneNonce
                )
        )
        #expect(
            base
                != ShortAuthString.make(
                    macID: macID,
                    macPublic: macPublic,
                    phonePublic: phonePublic,
                    macNonce: PairingHandshake.makeNonce(),
                    phoneNonce: phoneNonce
                )
        )
        #expect(
            base
                != ShortAuthString.make(
                    macID: macID,
                    macPublic: macPublic,
                    phonePublic: phonePublic,
                    macNonce: macNonce,
                    phoneNonce: PairingHandshake.makeNonce()
                )
        )
    }

    @Test func differentKeyGivesDifferentSAS() {
        let mac = PairingHandshake.makePrivateKey()
        let phone = PairingHandshake.makePrivateKey()
        let stranger = PairingHandshake.makePrivateKey()
        let honest = ShortAuthString.make(
            macID: macID,
            macPublic: PairingHandshake.publicKey(mac),
            phonePublic: PairingHandshake.publicKey(phone),
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
        let swapped = ShortAuthString.make(
            macID: macID,
            macPublic: PairingHandshake.publicKey(mac),
            phonePublic: PairingHandshake.publicKey(stranger),
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
        #expect(honest != swapped)
    }

    @Test func commitmentRoundTrip() {
        let publicKey = Data(repeating: 7, count: 32)
        let nonce = PairingHandshake.makeNonce()
        let commitment = PairingCommitment.make(publicKey: publicKey, nonce: nonce)
        #expect(commitment.count == PairingCommitment.length)
        #expect(PairingCommitment.verify(commitment, publicKey: publicKey, nonce: nonce))
        #expect(!PairingCommitment.verify(commitment, publicKey: publicKey, nonce: Data(repeating: 1, count: 16)))
    }

    @Test func sealedSecretRoundTrips() throws {
        let mac = PairingHandshake.makePrivateKey()
        let phone = PairingHandshake.makePrivateKey()
        let secret = Data((0..<16).map { UInt8($0) })
        let sealed = try PairingHandshake.sealSecret(
            secret,
            privateKey: mac,
            peerPublic: PairingHandshake.publicKey(phone),
            macID: macID,
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
        #expect(sealed != secret)
        let opened = try PairingHandshake.openSecret(
            sealed,
            privateKey: phone,
            peerPublic: PairingHandshake.publicKey(mac),
            macID: macID,
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
        #expect(opened == secret)
        let commit = PairingProof.encodeCommit(PairingCommitment.make(publicKey: PairingHandshake.publicKey(phone), nonce: phoneNonce))
        #expect(commit.count == PairingProof.commitLength)
        let decodedCommit = try PairingProof.decodeCommit(commit)
        #expect(decodedCommit.count == PairingCommitment.length)
        #expect(PairingCommitment.verify(
            decodedCommit,
            publicKey: PairingHandshake.publicKey(phone),
            nonce: phoneNonce
        ))
        let reveal = PairingProof.encodeReveal(publicKey: PairingHandshake.publicKey(phone), nonce: phoneNonce)
        let decodedReveal = try PairingProof.decodeReveal(reveal)
        #expect(decodedReveal.publicKey == PairingHandshake.publicKey(phone))
        #expect(decodedReveal.nonce == phoneNonce)
        let offer = try PairingProof.decodeOffer(
            PairingProof.encodeOffer(publicKey: PairingHandshake.publicKey(mac), nonce: macNonce)
        )
        #expect(offer.publicKey == PairingHandshake.publicKey(mac))
        #expect(try PairingProof.decodeSealed(PairingProof.encodeSealed(sealed)) == sealed)
        #expect(throws: SitBreakBLEProtocol.CodecError.malformed) {
            try PairingProof.decodeSealed(PairingProof.encodeFailure())
        }
        #expect(PairingProof.isPending(PairingProof.encodePending()))
        #expect(PairingProof.isDenied(PairingProof.encodeDenied()))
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
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
        let stranger = PairingHandshake.makePrivateKey()
        var opened = false
        do {
            _ = try PairingHandshake.openSecret(
                sealed,
                privateKey: stranger,
                peerPublic: PairingHandshake.publicKey(mac),
                macID: macID,
                macNonce: macNonce,
                phoneNonce: phoneNonce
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
