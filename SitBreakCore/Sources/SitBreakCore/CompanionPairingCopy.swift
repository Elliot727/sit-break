import Foundation

/// Companion copy for pairing and protocol mismatch.
public enum CompanionPairingCopy {
    public static let unpaired = "Not paired"
    public static let waiting = "Waiting for the Mac to allow a new device"
    public static let updateAll = "Update Sit Break on all devices"
    public static let failed = "Could not pair. Start again on the Mac."
    public static let expired = "Start pairing on the Mac again."
    public static let lockedOut = "Too many tries. Start pairing on the Mac again."
    public static let looking = "Connecting…"
    public static let paired = "Paired"
    public static let waitingForApproval = "Waiting for the Mac to Allow"
    public static let denied = "Pairing denied on the Mac"

    public static func checkNumber(_ sas: ShortAuthString) -> String {
        "Check your Mac shows \(sas.display)"
    }
}
