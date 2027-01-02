import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct MessageAuthenticatorTests {
    private let secret = Data(repeating: 7, count: 16)
    private let nonce = Data(repeating: 3, count: 16)
    private var authenticator: MessageAuthenticator { MessageAuthenticator(secret: secret) }

    @Test func roundTripTagVerifies() {
        let payload = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 12, aptResetCompleted: true, breakID: 4))
        let tag = authenticator.tag(payload: payload, nonce: nonce, counter: 1)
        #expect(tag.count == MessageAuthenticator.tagLength)
        #expect(authenticator.verify(payload: payload, nonce: nonce, counter: 1, tag: tag))
    }

    @Test func wrongNonceFails() {
        let payload = SitBreakBLEProtocol.encodeSteps(9)
        let tag = authenticator.tag(payload: payload, nonce: nonce, counter: 2)
        let other = Data(repeating: 1, count: 16)
        #expect(!authenticator.verify(payload: payload, nonce: other, counter: 2, tag: tag))
    }

    @Test func wrongSecretFails() {
        let payload = SitBreakBLEProtocol.encodeStart(.init())
        let tag = authenticator.tag(payload: payload, nonce: nonce, counter: 3)
        let other = MessageAuthenticator(secret: Data(repeating: 8, count: 16))
        #expect(!other.verify(payload: payload, nonce: nonce, counter: 3, tag: tag))
    }

    @Test func sealedWriteFitsATT() throws {
        let payload = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 150, aptResetCompleted: true, breakID: 9))
        let sealed = AuthenticatedWrite.seal(payload: payload, nonce: nonce, counter: 1, authenticator: authenticator)
        #expect(sealed.count == 18)
        #expect(sealed.count <= 20)
        var replay = ReplayGuard()
        let opened = try AuthenticatedWrite.open(
            data: sealed,
            nonce: nonce,
            authenticator: authenticator,
            replay: &replay
        )
        #expect(opened == payload)
    }

    @Test func replayedCounterIsRejected() throws {
        let payload = SitBreakBLEProtocol.encodeConfig(.init(stepTarget: 100, aptResetEnabled: true))
        let first = AuthenticatedWrite.seal(payload: payload, nonce: nonce, counter: 4, authenticator: authenticator)
        var replay = ReplayGuard()
        _ = try AuthenticatedWrite.open(data: first, nonce: nonce, authenticator: authenticator, replay: &replay)
        #expect(throws: SitBreakBLEProtocol.CodecError.replayed) {
            try AuthenticatedWrite.open(data: first, nonce: nonce, authenticator: authenticator, replay: &replay)
        }
        let older = AuthenticatedWrite.seal(payload: payload, nonce: nonce, counter: 3, authenticator: authenticator)
        #expect(throws: SitBreakBLEProtocol.CodecError.replayed) {
            try AuthenticatedWrite.open(data: older, nonce: nonce, authenticator: authenticator, replay: &replay)
        }
        let next = AuthenticatedWrite.seal(payload: payload, nonce: nonce, counter: 5, authenticator: authenticator)
        #expect(try AuthenticatedWrite.open(data: next, nonce: nonce, authenticator: authenticator, replay: &replay) == payload)
    }

    @Test func bareUnlockIsNotAuthenticated() {
        let bare = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 1, aptResetCompleted: false, breakID: 1))
        #expect(throws: SitBreakBLEProtocol.CodecError.malformed) {
            try AuthenticatedWrite.decode(bare)
        }
    }

    @Test func wrapAndUnwrapSecret() throws {
        let code = PairingCode(digits: "424242")!
        let macID = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
        let secret = Data((0..<16).map { UInt8($0) })
        let wrapped = PairingProof.wrapSecret(secret, code: code, macID: macID, nonce: nonce)
        #expect(wrapped != secret)
        #expect(PairingProof.unwrapSecret(wrapped, code: code, macID: macID, nonce: nonce) == secret)
        let write = PairingProof.encodeWrite(proof: PairingProof.make(code: code, macID: macID, nonce: nonce))
        #expect(try PairingProof.decodeWrite(write).count == 16)
        let result = PairingProof.encodeResult(success: true, wrappedSecret: wrapped)
        #expect(try PairingProof.decodeResult(result) == wrapped)
        #expect(throws: SitBreakBLEProtocol.CodecError.malformed) {
            try PairingProof.decodeResult(PairingProof.encodeResult(success: false, wrappedSecret: Data()))
        }
    }
}
