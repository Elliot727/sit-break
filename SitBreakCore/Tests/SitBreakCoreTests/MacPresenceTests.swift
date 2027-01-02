import Testing
@testable import SitBreakCore

@Suite
struct MacPresenceTests {
    @Test(arguments: [
        PresenceCase(connected: true, label: "Mac out of range", expected: .online, blocks: false, title: "Mac"),
        PresenceCase(connected: false, label: "Looking for Mac…", expected: .searching, blocks: false, title: "Searching"),
        PresenceCase(connected: false, label: "Connecting…", expected: .searching, blocks: false, title: "Searching"),
        PresenceCase(connected: false, label: "Mac idle", expected: .searching, blocks: false, title: "Searching"),
        PresenceCase(connected: false, label: "Bluetooth off", expected: .bluetoothOff, blocks: true, title: "Bluetooth off"),
        PresenceCase(connected: false, label: "Bluetooth access denied", expected: .bluetoothDenied, blocks: true, title: "Bluetooth blocked"),
        PresenceCase(connected: false, label: "Mac out of range", expected: .offline, blocks: false, title: "Offline"),
        PresenceCase(connected: false, label: "Pair with your Mac", expected: .unpaired, blocks: false, title: "Pair with your Mac"),
        PresenceCase(
            connected: false,
            label: "Update Sit Break on all devices",
            expected: .needsUpdate,
            blocks: false,
            title: "Update Sit Break on all devices"
        ),
    ])
    func resolve(_ sample: PresenceCase) {
        let presence = MacPresence(isConnected: sample.connected, connectionLabel: sample.label)
        #expect(presence == sample.expected)
        #expect(presence.blocksNewBreak == sample.blocks)
        #expect(presence.title == sample.title)
    }
}

struct PresenceCase: Sendable {
    var connected: Bool
    var label: String
    var expected: MacPresence
    var blocks: Bool
    var title: String
}
