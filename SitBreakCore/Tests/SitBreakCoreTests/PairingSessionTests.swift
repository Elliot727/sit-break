import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct PairingSessionTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    @Test func acceptsAValidProofInsideTheWindow() {
        var session = PairingSession()
        session.begin(now: now)
        #expect(session.submit(valid: true, now: now) == .accepted)
        #expect(session.isListening)
    }

    @Test func expiresAfterTwoMinutes() {
        var session = PairingSession()
        session.begin(now: now)
        let late = now.addingTimeInterval(PairingSession.window)
        #expect(session.submit(valid: true, now: late) == .expired)
        let refreshed = session.refresh(now: late)
        #expect(!refreshed)
    }

    @Test func stillAcceptsJustBeforeExpiry() {
        var session = PairingSession()
        session.begin(now: now)
        let almost = now.addingTimeInterval(PairingSession.window - 0.01)
        #expect(session.submit(valid: true, now: almost) == .accepted)
    }

    @Test func keepsTheWindowOpenForASecondDevice() {
        var session = PairingSession()
        session.begin(now: now)
        #expect(session.submit(valid: true, now: now) == .accepted)
        #expect(session.submit(valid: true, now: now.addingTimeInterval(5)) == .accepted)
        #expect(session.isListening)
    }

    @Test func rateLimitsWrongAttempts() {
        var session = PairingSession()
        session.begin(now: now)
        for _ in 1..<PairingSession.maxAttempts {
            #expect(session.submit(valid: false, now: now) == .rejected)
        }
        #expect(session.submit(valid: false, now: now) == .lockedOut)
        #expect(!session.isListening)
        #expect(session.submit(valid: true, now: now) == .expired)
    }

    @Test func idleSubmitIsExpired() {
        var session = PairingSession()
        #expect(session.submit(valid: true, now: now) == .expired)
    }

    @Test func beginReplacesTheWindow() {
        var session = PairingSession()
        session.begin(now: now)
        session.begin(now: now.addingTimeInterval(10))
        #expect(session.remainingSeconds(now: now.addingTimeInterval(10)) == 120)
    }
}
