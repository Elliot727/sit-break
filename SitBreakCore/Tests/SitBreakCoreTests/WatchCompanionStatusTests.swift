import XCTest
@testable import SitBreakCore

final class WatchCompanionStatusTests: XCTestCase {
    func testUnsupportedWinsEvenIfOtherFlagsAreTrue() {
        let status = WatchCompanionStatus.resolve(
            isSupported: false,
            isPaired: true,
            isInstalled: true,
            activation: .activated
        )
        XCTAssertEqual(status, .unsupported)
        XCTAssertEqual(status.settingsLabel, "Unavailable")
    }

    func testUnknownWhileActivationIsPending() {
        let status = WatchCompanionStatus.resolve(
            isSupported: true,
            isPaired: true,
            isInstalled: true,
            activation: .pending
        )
        XCTAssertEqual(status, .unknown)
        XCTAssertEqual(status.settingsLabel, "Checking…")
    }

    func testFailedActivationIsUnavailableNotChecking() {
        let status = WatchCompanionStatus.resolve(
            isSupported: true,
            isPaired: true,
            isInstalled: true,
            activation: .failed
        )
        XCTAssertEqual(status, .unsupported)
        XCTAssertEqual(status.settingsLabel, "Unavailable")
    }

    func testUnpairedBeforeInstallIsConsulted() {
        let status = WatchCompanionStatus.resolve(
            isSupported: true,
            isPaired: false,
            isInstalled: true,
            activation: .activated
        )
        XCTAssertEqual(status, .unpaired)
        XCTAssertEqual(status.settingsLabel, "Not paired")
    }

    func testPairedWithoutWatchApp() {
        let status = WatchCompanionStatus.resolve(
            isSupported: true,
            isPaired: true,
            isInstalled: false,
            activation: .activated
        )
        XCTAssertEqual(status, .notInstalled)
        XCTAssertEqual(status.settingsLabel, "Not installed")
    }

    func testInstalledOnPairedWatch() {
        let status = WatchCompanionStatus.resolve(
            isSupported: true,
            isPaired: true,
            isInstalled: true,
            activation: .activated
        )
        XCTAssertEqual(status, .installed)
        XCTAssertEqual(status.settingsLabel, "Installed")
    }
}
