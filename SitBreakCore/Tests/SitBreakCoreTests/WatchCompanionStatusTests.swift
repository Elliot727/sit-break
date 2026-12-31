import XCTest
@testable import SitBreakCore

final class WatchCompanionStatusTests: XCTestCase {
    func testUnsupportedWinsEvenIfOtherFlagsAreTrue() {
        let status = WatchCompanionStatus.resolve(
            isSupported: false,
            isPaired: true,
            isInstalled: true,
            isActivated: true
        )
        XCTAssertEqual(status, .unsupported)
        XCTAssertEqual(status.settingsLabel, "Unavailable")
    }

    func testUnknownUntilSessionActivates() {
        let status = WatchCompanionStatus.resolve(
            isSupported: true,
            isPaired: true,
            isInstalled: true,
            isActivated: false
        )
        XCTAssertEqual(status, .unknown)
        XCTAssertEqual(status.settingsLabel, "Checking…")
    }

    func testUnpairedBeforeInstallIsConsulted() {
        let status = WatchCompanionStatus.resolve(
            isSupported: true,
            isPaired: false,
            isInstalled: true,
            isActivated: true
        )
        XCTAssertEqual(status, .unpaired)
        XCTAssertEqual(status.settingsLabel, "Not paired")
    }

    func testPairedWithoutWatchApp() {
        let status = WatchCompanionStatus.resolve(
            isSupported: true,
            isPaired: true,
            isInstalled: false,
            isActivated: true
        )
        XCTAssertEqual(status, .notInstalled)
        XCTAssertEqual(status.settingsLabel, "Not installed")
    }

    func testInstalledOnPairedWatch() {
        let status = WatchCompanionStatus.resolve(
            isSupported: true,
            isPaired: true,
            isInstalled: true,
            isActivated: true
        )
        XCTAssertEqual(status, .installed)
        XCTAssertEqual(status.settingsLabel, "Installed")
    }
}
