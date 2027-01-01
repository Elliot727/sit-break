/// Companion BLE presence shown on iPhone and Watch.
public enum MacPresence: Equatable, Sendable {
    case online
    case searching
    case offline
    case bluetoothOff
    case bluetoothDenied

    public init(isConnected: Bool, connectionLabel: String) {
        if isConnected {
            self = .online
            return
        }
        switch connectionLabel {
        case "Looking for Mac…", "Connecting…", "Mac idle":
            self = .searching
        case "Bluetooth off":
            self = .bluetoothOff
        case "Bluetooth access denied":
            self = .bluetoothDenied
        default:
            self = .offline
        }
    }

    public var title: String {
        switch self {
        case .online: "Mac"
        case .searching: "Searching"
        case .offline: "Offline"
        case .bluetoothOff: "Bluetooth off"
        case .bluetoothDenied: "Bluetooth blocked"
        }
    }

    /// A new walk cannot reach the Mac while the radio is off or blocked.
    public var blocksNewBreak: Bool {
        switch self {
        case .bluetoothOff, .bluetoothDenied: true
        case .online, .searching, .offline: false
        }
    }
}
