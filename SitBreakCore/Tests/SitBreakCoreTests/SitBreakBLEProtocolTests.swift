import XCTest
@testable import SitBreakCore

final class SitBreakBLEProtocolTests: XCTestCase {
    func testUnlockCodecRoundTrip() throws {
        let payload = UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: 0x0102)
        let data = SitBreakBLEProtocol.encodeUnlock(payload)
        XCTAssertEqual(Array(data), [3, 150, 0, 1, 2, 1])
        let decoded = try SitBreakBLEProtocol.decodeUnlock(data)
        XCTAssertEqual(decoded, payload)
        XCTAssertEqual(decoded.command, "UNLOCK")
        XCTAssertEqual(decoded.steps, 150)
        XCTAssertTrue(decoded.aptResetCompleted)
        XCTAssertEqual(decoded.breakID, 0x0102)
    }

    func testLegacyUnlockHasNoBreakID() throws {
        let decoded = try SitBreakBLEProtocol.decodeUnlock(Data([3, 150, 0, 1]))
        XCTAssertEqual(decoded.steps, 150)
        XCTAssertTrue(decoded.aptResetCompleted)
        XCTAssertEqual(decoded.breakID, 0)
    }

    func testUnlockWithoutAPT() throws {
        let payload = UnlockPayload(steps: 162, aptResetCompleted: false)
        let decoded = try SitBreakBLEProtocol.decodeUnlock(SitBreakBLEProtocol.encodeUnlock(payload))
        XCTAssertEqual(decoded.steps, 162)
        XCTAssertFalse(decoded.aptResetCompleted)
    }

    func testStatusCodecRoundTrip() throws {
        let payload = StatusPayload(
            phase: .sitting,
            remainingSeconds: 84,
            paused: false,
            stepTarget: 150,
            aptResetEnabled: true,
            liveSteps: 40
        )
        let data = SitBreakBLEProtocol.encodeStatus(payload)
        XCTAssertEqual(data.count, 19)
        XCTAssertLessThanOrEqual(data.count, 20)
        let decoded = try SitBreakBLEProtocol.decodeStatus(data)
        XCTAssertEqual(decoded, payload)
        XCTAssertEqual(decoded.companionLabel, "Sitting 1:24")
        XCTAssertEqual(decoded.liveSteps, 40)
        XCTAssertEqual(decoded.breakID, 0)
    }

    func testMicrophoneFlagStaysInTheStatusPacket() throws {
        let payload = StatusPayload(
            phase: .approachingLock,
            remainingSeconds: 12,
            paused: true,
            microphoneInUse: true
        )
        let data = SitBreakBLEProtocol.encodeStatus(payload)
        XCTAssertEqual(data.count, 19)
        XCTAssertEqual(data[2] & 0x04, 0x04)
        XCTAssertEqual(data[2] & 0x01, 0x01)
        let decoded = try SitBreakBLEProtocol.decodeStatus(data)
        XCTAssertEqual(decoded, payload)
        XCTAssertEqual(decoded.companionLabel, "Microphone in use 0:12")
        XCTAssertFalse(decoded.countsDownLocally)
        XCTAssertEqual(decoded.remaining(at: Date().addingTimeInterval(100)), 12)
    }

    func testLegacyDimByteStillMeansABreak() throws {
        var data = SitBreakBLEProtocol.encodeStatus(StatusPayload(phase: .activeBreak, breakID: 99))
        XCTAssertEqual(data.count, 19)
        XCTAssertEqual(data[1], 4)
        XCTAssertEqual(try SitBreakBLEProtocol.decodeStatus(data).breakID, 99)
        data[1] = 3
        let decoded = try SitBreakBLEProtocol.decodeStatus(data)
        XCTAssertEqual(decoded.state, "activeBreak")
        XCTAssertEqual(decoded.companionLabel, "On a break")
    }

    func testStatusLabels() {
        XCTAssertEqual(StatusPayload(phase: .idle).companionLabel, "Idle")
        XCTAssertEqual(StatusPayload(phase: .activeBreak).companionLabel, "On a break")
        XCTAssertEqual(
            StatusPayload(phase: .sitting, remainingSeconds: 60, paused: true).companionLabel,
            "Paused 1:00"
        )
    }

    func testCountdownUsesAdvertisedStart() {
        let start: TimeInterval = 1_700_000_000
        let payload = StatusPayload(
            phase: .sitting,
            remainingSeconds: 1_800,
            startedAt: start,
            sitDuration: 1_800
        )
        let later = Date(timeIntervalSince1970: start + 90)
        XCTAssertEqual(payload.remaining(at: later), 1_710)
        XCTAssertEqual(payload.companionLabel(at: later), "Sitting 28:30")
        XCTAssertTrue(payload.countsDownLocally)

        var paused = payload
        paused.paused = true
        paused.remainingSeconds = 1_000
        XCTAssertEqual(paused.remaining(at: later), 1_000)
        XCTAssertEqual(paused.companionLabel(at: later), "Paused 16:40")
        XCTAssertFalse(paused.countsDownLocally)
    }

    func testStatusWithoutStartTimeStaysFrozen() throws {
        let payload = StatusPayload(
            phase: .sitting,
            remainingSeconds: 84,
            stepTarget: 150,
            liveSteps: 12
        )
        let decoded = try SitBreakBLEProtocol.decodeStatus(SitBreakBLEProtocol.encodeStatus(payload))
        XCTAssertNil(decoded.startedAt)
        XCTAssertEqual(decoded.sitDuration, 1_800)
        XCTAssertEqual(decoded.liveSteps, 12)
        XCTAssertEqual(decoded.remaining(at: Date()), 84)
        XCTAssertFalse(decoded.countsDownLocally)
        XCTAssertEqual(decoded.breakID, 0)
    }

    func testLegacyStatusHasNoBreakID() throws {
        var data = SitBreakBLEProtocol.encodeStatus(StatusPayload(phase: .activeBreak, breakID: 7))
        data = Data(data.prefix(17))
        let decoded = try SitBreakBLEProtocol.decodeStatus(data)
        XCTAssertEqual(decoded.state, "activeBreak")
        XCTAssertEqual(decoded.breakID, 0)
    }

    func testCommandPacketsAreSmall() throws {
        let start = SitBreakBLEProtocol.encodeStart(.init())
        XCTAssertEqual(Array(start), [2])
        XCTAssertEqual(try SitBreakBLEProtocol.decodeStart(start).command, "START")

        let end = SitBreakBLEProtocol.encodeEnd()
        XCTAssertEqual(Array(end), [5])
        XCTAssertNoThrow(try SitBreakBLEProtocol.decodeEnd(end))

        let steps = SitBreakBLEProtocol.encodeSteps(1500)
        XCTAssertEqual(Array(steps), [6, 220, 5])
        XCTAssertEqual(try SitBreakBLEProtocol.decodeSteps(steps), 1500)

        let config = SitBreakBLEProtocol.ConfigPayload(stepTarget: 200, aptResetEnabled: false)
        let encodedConfig = SitBreakBLEProtocol.encodeConfig(config)
        XCTAssertEqual(encodedConfig.count, 4)
        let decoded = try SitBreakBLEProtocol.decodeConfig(encodedConfig)
        XCTAssertEqual(decoded, config)
        XCTAssertEqual(decoded.command, "CONFIG")

        let full = SitBreakBLEProtocol.ConfigPayload(
            stepTarget: 150,
            aptResetEnabled: true,
            sitDurationMinutes: 45,
            holdForMicrophone: false
        )
        let encodedFull = SitBreakBLEProtocol.encodeConfig(full)
        XCTAssertEqual(encodedFull.count, 5)
        XCTAssertEqual(try SitBreakBLEProtocol.decodeConfig(encodedFull), full)
    }

    func testPacketsFitDefaultATTPayload() {
        let status = SitBreakBLEProtocol.encodeStatus(StatusPayload(phase: .activeBreak, breakID: 99))
        let unlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 150, aptResetCompleted: true, breakID: 99))
        XCTAssertEqual(status.count, 19)
        XCTAssertEqual(unlock.count, 6)
        XCTAssertLessThanOrEqual(status.count, 20)
        XCTAssertLessThanOrEqual(unlock.count, 20)
        XCTAssertLessThanOrEqual(SitBreakBLEProtocol.encodeStart(.init()).count, 20)
        XCTAssertLessThanOrEqual(SitBreakBLEProtocol.encodeEnd().count, 20)
        XCTAssertLessThanOrEqual(SitBreakBLEProtocol.encodeSteps(150).count, 20)
    }

    func testRejectsTruncatedPackets() {
        XCTAssertThrowsError(try SitBreakBLEProtocol.decodeUnlock(Data([0x53, 0x42])))
        XCTAssertThrowsError(try SitBreakBLEProtocol.decodeStatus(Data([1])))
        XCTAssertThrowsError(try SitBreakBLEProtocol.decodeSteps(Data([6, 1])))
        let unlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 1, aptResetCompleted: false))
        XCTAssertThrowsError(try SitBreakBLEProtocol.decodeStatus(unlock))
        XCTAssertThrowsError(try SitBreakBLEProtocol.decodeEnd(Data([2])))
    }

    func testStableUUIDsMatchWatchCompanion() {
        XCTAssertEqual(SitBreakBLEProtocol.serviceUUIDString, "A15B1701-5B17-4AE0-9A4E-53495442524B")
        XCTAssertEqual(SitBreakBLEProtocol.unlockCharacteristicUUIDString, "A15B1702-5B17-4AE0-9A4E-53495442524B")
        XCTAssertEqual(SitBreakBLEProtocol.statusCharacteristicUUIDString, "A15B1703-5B17-4AE0-9A4E-53495442524B")
        XCTAssertEqual(SitBreakBLEProtocol.serviceUUID.uuidString, SitBreakBLEProtocol.serviceUUIDString)
        XCTAssertEqual(SitBreakBLEProtocol.unlockCharacteristicUUID.uuidString, SitBreakBLEProtocol.unlockCharacteristicUUIDString)
        XCTAssertEqual(SitBreakBLEProtocol.statusCharacteristicUUID.uuidString, SitBreakBLEProtocol.statusCharacteristicUUIDString)
    }
}
