import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct SitBreakIdentityTests {
    @Test func identityRoundTrip() throws {
        let macID = UUID(uuidString: "ABCDEF01-2345-6789-ABCD-EF0123456789")!
        let identity = SitBreakIdentity(
            protocolVersion: SitBreakBLEProtocol.protocolVersion,
            pairingMode: true,
            macID: macID,
            secretEpoch: 7
        )
        let data = identity.encode()
        #expect(data.count == 20)
        let decoded = try SitBreakIdentity.decode(data)
        #expect(decoded == identity)
        #expect(data[0] == SitBreakBLEProtocol.protocolVersion)
    }

    @Test func versionMismatchWhenMissingOrOld() {
        #expect(ProtocolCompatibility.check(found: nil) == .mismatch)
        #expect(ProtocolCompatibility.check(found: 1) == .mismatch)
        #expect(ProtocolCompatibility.check(found: 2) == .mismatch)
        #expect(ProtocolCompatibility.check(found: SitBreakBLEProtocol.protocolVersion) == .compatible)
    }

    @Test func discoveryRequiresThePairedMac() {
        let ours = UUID()
        let other = UUID()
        let credential = PairedMacCredential(macID: ours, secret: Data(repeating: 1, count: 16), secretEpoch: 1)
        let matching = SitBreakIdentity(
            protocolVersion: SitBreakBLEProtocol.protocolVersion,
            pairingMode: false,
            macID: ours,
            secretEpoch: 1
        )
        #expect(MacDiscoveryPolicy.decide(credential: credential, identity: matching, pairingInProgress: false) == .adopt)
        let stranger = SitBreakIdentity(
            protocolVersion: SitBreakBLEProtocol.protocolVersion,
            pairingMode: true,
            macID: other,
            secretEpoch: 1
        )
        #expect(MacDiscoveryPolicy.decide(credential: credential, identity: stranger, pairingInProgress: false) == .wrongMac)
        let rotated = SitBreakIdentity(
            protocolVersion: SitBreakBLEProtocol.protocolVersion,
            pairingMode: false,
            macID: ours,
            secretEpoch: 2
        )
        #expect(MacDiscoveryPolicy.decide(credential: credential, identity: rotated, pairingInProgress: false) == .unpaired)
        #expect(MacDiscoveryPolicy.decide(credential: credential, identity: nil, pairingInProgress: false) == .versionMismatch)
        let pairing = SitBreakIdentity(
            protocolVersion: SitBreakBLEProtocol.protocolVersion,
            pairingMode: true,
            macID: ours,
            secretEpoch: 3
        )
        #expect(MacDiscoveryPolicy.decide(credential: nil, identity: pairing, pairingInProgress: true) == .submitPairing)
        let idle = SitBreakIdentity(
            protocolVersion: SitBreakBLEProtocol.protocolVersion,
            pairingMode: false,
            macID: ours,
            secretEpoch: 3
        )
        #expect(MacDiscoveryPolicy.decide(credential: nil, identity: idle, pairingInProgress: true) == .notPairing)
        #expect(MacDiscoveryPolicy.decide(credential: nil, identity: idle, pairingInProgress: false) == .unpaired)
        let old = SitBreakIdentity(protocolVersion: 1, pairingMode: true, macID: ours, secretEpoch: 1)
        #expect(MacDiscoveryPolicy.decide(credential: nil, identity: old, pairingInProgress: true) == .versionMismatch)
    }
}
