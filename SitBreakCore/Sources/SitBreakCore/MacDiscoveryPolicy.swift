import Foundation

/// After reading identity, whether this GATT link is our Mac.
public enum MacDiscoveryDecision: Equatable, Sendable {
    case adopt
    case submitPairing
    case wrongMac
    case notPairing
    case versionMismatch
    case unpaired
}

public enum MacDiscoveryPolicy {
    public static func decide(
        credential: PairedMacCredential?,
        identity: SitBreakIdentity?,
        pairingInProgress: Bool
    ) -> MacDiscoveryDecision {
        guard let identity else { return .versionMismatch }
        if ProtocolCompatibility.check(found: identity.protocolVersion) == .mismatch {
            return .versionMismatch
        }
        if let credential {
            if credential.macID != identity.macID {
                return .wrongMac
            }
            if credential.secretEpoch != identity.secretEpoch {
                return .unpaired
            }
            return .adopt
        }
        if pairingInProgress, identity.pairingMode {
            return .submitPairing
        }
        if pairingInProgress {
            return .notPairing
        }
        return .unpaired
    }
}
