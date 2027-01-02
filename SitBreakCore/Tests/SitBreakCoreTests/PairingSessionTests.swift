import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct PairingSessionTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)
    private let phone = UUID(uuidString: "AAAAAAAA-AAAA-AAAA-AAAA-AAAAAAAAAAAA")!
    private let other = UUID(uuidString: "BBBBBBBB-BBBB-BBBB-BBBB-BBBBBBBBBBBB")!
    private let macID = UUID(uuidString: "11111111-2222-3333-4444-555555555555")!
    private let macPublic = Data(repeating: 1, count: 32)
    private let phonePublic = Data(repeating: 2, count: 32)
    private let macNonce = Data(repeating: 3, count: 16)
    private let phoneNonce = Data(repeating: 4, count: 16)

    private var sas: ShortAuthString {
        ShortAuthString.make(
            macID: macID,
            macPublic: macPublic,
            phonePublic: phonePublic,
            macNonce: macNonce,
            phoneNonce: phoneNonce
        )
    }

    @Test func revealBeforeCommitIsRejected() {
        var session = PairingSession()
        session.begin(now: now)
        #expect(
            session.noteReveal(
                central: phone,
                publicKey: phonePublic,
                nonce: phoneNonce,
                sas: sas,
                now: now
            ) == .rejected
        )
        #expect(!session.canSeal(phone))
    }

    @Test func commitmentMismatchIsRejected() {
        var session = PairingSession()
        session.begin(now: now)
        _ = session.noteCommit(
            central: phone,
            commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
            now: now
        )
        #expect(
            session.noteReveal(
                central: phone,
                publicKey: Data(repeating: 9, count: 32),
                nonce: phoneNonce,
                sas: sas,
                now: now
            ) == .rejected
        )
        #expect(session.pendingApproval == nil)
        #expect(!session.canSeal(phone))
    }

    @Test func noSecretBeforeAllow() {
        var session = PairingSession()
        session.begin(now: now)
        _ = session.noteCommit(
            central: phone,
            commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
            now: now
        )
        #expect(
            session.noteReveal(
                central: phone,
                publicKey: phonePublic,
                nonce: phoneNonce,
                sas: sas,
                now: now
            ) == .awaitingApproval(sas)
        )
        #expect(!session.canSeal(phone))
        #expect(session.allow(central: phone, now: now) == .sealedAllowed)
        #expect(session.canSeal(phone))
        let taken = session.takeApproval(phone)
        #expect(taken)
        #expect(!session.canSeal(phone))
        #expect(session.isListening)
    }

    @Test func denyEndsTheSession() {
        var session = PairingSession()
        session.begin(now: now)
        _ = session.noteCommit(
            central: phone,
            commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
            now: now
        )
        _ = session.noteReveal(
            central: phone,
            publicKey: phonePublic,
            nonce: phoneNonce,
            sas: sas,
            now: now
        )
        #expect(session.deny(central: phone, now: now) == .denied)
        #expect(session.pendingApproval == nil)
        #expect(!session.canSeal(phone))
        #expect(session.isListening)
    }

    @Test func approvalTimesOutWithTheWindow() {
        var session = PairingSession()
        session.begin(now: now)
        _ = session.noteCommit(
            central: phone,
            commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
            now: now
        )
        _ = session.noteReveal(
            central: phone,
            publicKey: phonePublic,
            nonce: phoneNonce,
            sas: sas,
            now: now
        )
        let late = now.addingTimeInterval(PairingSession.window)
        #expect(session.allow(central: phone, now: late) == .expired)
        #expect(!session.isListening)
        #expect(!session.canSeal(phone))
    }

    @Test func secondConcurrentRequestIsRejected() {
        var session = PairingSession()
        session.begin(now: now)
        _ = session.noteCommit(
            central: phone,
            commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
            now: now
        )
        _ = session.noteReveal(
            central: phone,
            publicKey: phonePublic,
            nonce: phoneNonce,
            sas: sas,
            now: now
        )
        #expect(
            session.noteCommit(
                central: other,
                commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
                now: now
            ) == .busy
        )
        #expect(
            session.noteReveal(
                central: other,
                publicKey: phonePublic,
                nonce: phoneNonce,
                sas: sas,
                now: now
            ) == .busy
        )
        #expect(session.pendingApproval?.central == phone)
    }

    @Test func windowStaysOpenForASecondDeviceAfterAllow() {
        var session = PairingSession()
        session.begin(now: now)
        _ = session.noteCommit(
            central: phone,
            commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
            now: now
        )
        _ = session.noteReveal(
            central: phone,
            publicKey: phonePublic,
            nonce: phoneNonce,
            sas: sas,
            now: now
        )
        #expect(session.allow(central: phone, now: now) == .sealedAllowed)
        #expect(
            session.noteCommit(
                central: other,
                commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
                now: now
            ) == .committed
        )
        #expect(
            session.noteReveal(
                central: other,
                publicKey: phonePublic,
                nonce: phoneNonce,
                sas: sas,
                now: now.addingTimeInterval(5)
            ) == .awaitingApproval(sas)
        )
    }

    @Test func expiresAfterTwoMinutes() {
        var session = PairingSession()
        session.begin(now: now)
        let late = now.addingTimeInterval(PairingSession.window)
        #expect(
            session.noteCommit(
                central: phone,
                commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
                now: late
            ) == .expired
        )
        let stillOpen = session.refresh(now: late)
        #expect(!stillOpen)
    }

    @Test func stillAcceptsJustBeforeExpiry() {
        var session = PairingSession()
        session.begin(now: now)
        let almost = now.addingTimeInterval(PairingSession.window - 0.01)
        #expect(
            session.noteCommit(
                central: phone,
                commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
                now: almost
            ) == .committed
        )
    }

    @Test func rateLimitsWrongAttempts() {
        var session = PairingSession()
        session.begin(now: now)
        for _ in 1..<PairingSession.maxAttempts {
            #expect(
                session.noteReveal(
                    central: phone,
                    publicKey: phonePublic,
                    nonce: phoneNonce,
                    sas: sas,
                    now: now
                ) == .rejected
            )
        }
        #expect(
            session.noteReveal(
                central: phone,
                publicKey: phonePublic,
                nonce: phoneNonce,
                sas: sas,
                now: now
            ) == .lockedOut
        )
        #expect(!session.isListening)
    }

    @Test func idleSubmitIsExpired() {
        var session = PairingSession()
        #expect(
            session.noteCommit(
                central: phone,
                commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
                now: now
            ) == .expired
        )
    }

    @Test func beginReplacesTheWindow() {
        var session = PairingSession()
        session.begin(now: now)
        session.begin(now: now.addingTimeInterval(10))
        #expect(session.remainingSeconds(now: now.addingTimeInterval(10)) == 120)
        #expect(session.commitments.isEmpty)
        #expect(session.offered.isEmpty)
    }

    @Test func sameCommitmentIsIdempotent() {
        var session = PairingSession()
        session.begin(now: now)
        let commitment = PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce)
        #expect(session.noteCommit(central: phone, commitment: commitment, now: now) == .committed)
        #expect(session.noteCommit(central: phone, commitment: commitment, now: now) == .committed)
        #expect(session.commitments[phone] == commitment)
    }

    @Test func commitmentCanChangeBeforeMacOffer() {
        var session = PairingSession()
        session.begin(now: now)
        let first = PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce)
        let second = PairingCommitment.make(publicKey: Data(repeating: 8, count: 32), nonce: phoneNonce)
        #expect(session.noteCommit(central: phone, commitment: first, now: now) == .committed)
        #expect(session.noteCommit(central: phone, commitment: second, now: now) == .committed)
        #expect(session.commitments[phone] == second)
    }

    @Test func commitmentIsFrozenAfterMacOffer() {
        var session = PairingSession()
        session.begin(now: now)
        let first = PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce)
        let grind = PairingCommitment.make(publicKey: Data(repeating: 8, count: 32), nonce: phoneNonce)
        #expect(session.noteCommit(central: phone, commitment: first, now: now) == .committed)
        let offered = session.noteMacOffered(central: phone, now: now)
        #expect(offered)
        #expect(session.noteCommit(central: phone, commitment: grind, now: now) == .rejected)
        #expect(session.commitments[phone] == first)
        #expect(session.noteCommit(central: phone, commitment: first, now: now) == .committed)
        #expect(
            session.noteReveal(
                central: phone,
                publicKey: phonePublic,
                nonce: phoneNonce,
                sas: sas,
                now: now
            ) == .awaitingApproval(sas)
        )
    }

    @Test func macDoesNotOfferBeforeCommit() {
        var session = PairingSession()
        session.begin(now: now)
        let offered = session.noteMacOffered(central: phone, now: now)
        #expect(!offered)
        #expect(session.offered.isEmpty)
    }

    @Test func revealMismatchKeepsFrozenCommitment() {
        var session = PairingSession()
        session.begin(now: now)
        let commitment = PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce)
        _ = session.noteCommit(central: phone, commitment: commitment, now: now)
        let offered = session.noteMacOffered(central: phone, now: now)
        #expect(offered)
        #expect(
            session.noteReveal(
                central: phone,
                publicKey: Data(repeating: 9, count: 32),
                nonce: phoneNonce,
                sas: sas,
                now: now
            ) == .rejected
        )
        #expect(session.commitments[phone] == commitment)
        #expect(session.offered.contains(phone))
        #expect(
            session.noteReveal(
                central: phone,
                publicKey: phonePublic,
                nonce: phoneNonce,
                sas: sas,
                now: now
            ) == .awaitingApproval(sas)
        )
    }

    @Test func abortEndsPendingApproval() {
        var session = PairingSession()
        session.begin(now: now)
        _ = session.noteCommit(
            central: phone,
            commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
            now: now
        )
        _ = session.noteMacOffered(central: phone, now: now)
        _ = session.noteReveal(
            central: phone,
            publicKey: phonePublic,
            nonce: phoneNonce,
            sas: sas,
            now: now
        )
        #expect(session.abort(central: phone, now: now) == .denied)
        #expect(session.pendingApproval == nil)
        #expect(session.commitments[phone] == nil)
        #expect(session.isListening)
        #expect(
            session.noteCommit(
                central: other,
                commitment: PairingCommitment.make(publicKey: phonePublic, nonce: phoneNonce),
                now: now
            ) == .committed
        )
    }
}
