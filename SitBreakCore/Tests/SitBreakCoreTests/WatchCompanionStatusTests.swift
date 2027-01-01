import Testing
@testable import SitBreakCore

@Suite
struct WatchCompanionStatusTests {
    @Test(arguments: [
        WatchStatusCase(
            isSupported: false,
            isPaired: true,
            isInstalled: true,
            activation: .activated,
            expected: .unsupported,
            label: "Unavailable"
        ),
        WatchStatusCase(
            isSupported: true,
            isPaired: true,
            isInstalled: true,
            activation: .pending,
            expected: .unknown,
            label: "Checking…"
        ),
        WatchStatusCase(
            isSupported: true,
            isPaired: true,
            isInstalled: true,
            activation: .failed,
            expected: .unsupported,
            label: "Unavailable"
        ),
        WatchStatusCase(
            isSupported: true,
            isPaired: false,
            isInstalled: true,
            activation: .activated,
            expected: .unpaired,
            label: "Not paired"
        ),
        WatchStatusCase(
            isSupported: true,
            isPaired: true,
            isInstalled: false,
            activation: .activated,
            expected: .notInstalled,
            label: "Not installed"
        ),
        WatchStatusCase(
            isSupported: true,
            isPaired: true,
            isInstalled: true,
            activation: .activated,
            expected: .installed,
            label: "Installed"
        ),
    ])
    func resolve(_ sample: WatchStatusCase) {
        let status = WatchCompanionStatus.resolve(
            isSupported: sample.isSupported,
            isPaired: sample.isPaired,
            isInstalled: sample.isInstalled,
            activation: sample.activation
        )
        #expect(status == sample.expected)
        #expect(status.settingsLabel == sample.label)
    }
}

struct WatchStatusCase: Sendable {
    var isSupported: Bool
    var isPaired: Bool
    var isInstalled: Bool
    var activation: WatchConnectivityActivation
    var expected: WatchCompanionStatus
    var label: String
}
