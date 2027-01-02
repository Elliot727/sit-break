import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct PairingSessionTests {
    private let macID = UUID(uuidString: "AAAAAAAA-BBBB-CCCC-DDDD-EEEEEEEEEEEE")!
    private let nonce = Data(repeating: 9, count: 16)
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    @Test func acceptsAValidProofInsideTheWindow() {
        var session = PairingSession()
        let code = PairingCode(digits: "123456")!
        session.begin(code: code, now: now)
        let proof = PairingProof.make(code: code, macID: macID, nonce: nonce)
        #expect(session.submit(proof: proof, nonce: nonce, macID: macID, now: now) == .accepted)
        #expect(!session.isListening)
    }

    @Test func expiresAfterTwoMinutes() {
        var session = PairingSession()
        let code = PairingCode(digits: "123456")!
        session.begin(code: code, now: now)
        let proof = PairingProof.make(code: code, macID: macID, nonce: nonce)
        let late = now.addingTimeInterval(PairingSession.window)
        #expect(session.submit(proof: proof, nonce: nonce, macID: macID, now: late) == .expired)
        #expect(!session.refresh(now: late))
    }

    @Test func stillAcceptsJustBeforeExpiry() {
        var session = PairingSession()
        let code = PairingCode(digits: "000001")!
        session.begin(code: code, now: now)
        let proof = PairingProof.make(code: code, macID: macID, nonce: nonce)
        let almost = now.addingTimeInterval(PairingSession.window - 0.01)
        #expect(session.submit(proof: proof, nonce: nonce, macID: macID, now: almost) == .accepted)
    }

    @Test func rateLimitsWrongAttempts() {
        var session = PairingSession()
        let code = PairingCode(digits: "654321")!
        session.begin(code: code, now: now)
        let wrong = PairingProof.make(code: PairingCode(digits: "111111")!, macID: macID, nonce: nonce)
        for _ in 1..<PairingSession.maxAttempts {
            #expect(session.submit(proof: wrong, nonce: nonce, macID: macID, now: now) == .rejected)
        }
        #expect(session.submit(proof: wrong, nonce: nonce, macID: macID, now: now) == .lockedOut)
        let right = PairingProof.make(code: code, macID: macID, nonce: nonce)
        #expect(session.submit(proof: right, nonce: nonce, macID: macID, now: now) == .lockedOut)
    }

    @Test func idleSubmitIsIdle() {
        var session = PairingSession()
        let proof = PairingProof.make(code: PairingCode(digits: "123456")!, macID: macID, nonce: nonce)
        #expect(session.submit(proof: proof, nonce: nonce, macID: macID, now: now) == .expired)
    }

    @Test func beginReplacesTheWindow() {
        var session = PairingSession()
        session.begin(code: PairingCode(digits: "111111")!, now: now)
        session.begin(code: PairingCode(digits: "222222")!, now: now.addingTimeInterval(10))
        #expect(session.displayedCode?.digits == "222222")
        #expect(session.remainingSeconds(now: now.addingTimeInterval(10)) == 120)
    }

    @Test func pairingCodeRejectsShortStrings() {
        #expect(PairingCode(digits: "12345") == nil)
        #expect(PairingCode(digits: "12345a") == nil)
        #expect(PairingCode(digits: " 12 34 56 ")?.digits == "123456")
        #expect(PairingCode(digits: "123456")?.display == "123 456")
    }
}
