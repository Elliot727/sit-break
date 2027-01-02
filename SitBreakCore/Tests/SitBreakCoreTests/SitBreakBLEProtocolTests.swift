import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct SitBreakBLEProtocolTests {
    @Test func unlockCodecRoundTrip() throws {
        let payload = UnlockPayload.unlock(steps: 150, aptResetCompleted: true, breakID: 0x0102)
        let data = SitBreakBLEProtocol.encodeUnlock(payload)
        #expect(Array(data) == [3, 150, 0, 1, 2, 1])
        let decoded = try SitBreakBLEProtocol.decodeUnlock(data)
        #expect(decoded == payload)
        #expect(decoded.command == "UNLOCK")
        #expect(decoded.steps == 150)
        #expect(decoded.aptResetCompleted)
        #expect(decoded.breakID == 0x0102)
    }

    @Test func rejectsOldUnlockWithoutBreakID() {
        #expect(throws: SitBreakBLEProtocol.CodecError.self) {
            try SitBreakBLEProtocol.decodeUnlock(Data([3, 150, 0, 1]))
        }
    }

    @Test func unlockWithoutAPT() throws {
        let payload = UnlockPayload(steps: 162, aptResetCompleted: false)
        let decoded = try SitBreakBLEProtocol.decodeUnlock(SitBreakBLEProtocol.encodeUnlock(payload))
        #expect(decoded.steps == 162)
        #expect(!decoded.aptResetCompleted)
    }

    @Test func statusCodecRoundTrip() throws {
        let payload = StatusPayload(
            phase: .sitting,
            remainingSeconds: 84,
            paused: false,
            stepTarget: 150,
            aptResetEnabled: true,
            liveSteps: 40
        )
        let data = SitBreakBLEProtocol.encodeStatus(payload)
        #expect(data.count == 19)
        #expect(data.count <= 20)
        let decoded = try SitBreakBLEProtocol.decodeStatus(data)
        #expect(decoded == payload)
        #expect(decoded.companionLabel == "Sitting 1:24")
        #expect(decoded.liveSteps == 40)
        #expect(decoded.breakID == 0)
    }

    @Test func microphoneFlagStaysInTheStatusPacket() throws {
        let payload = StatusPayload(
            phase: .approachingLock,
            remainingSeconds: 12,
            paused: true,
            microphoneInUse: true
        )
        let data = SitBreakBLEProtocol.encodeStatus(payload)
        #expect(data.count == 19)
        #expect(data[2] & 0x04 == 0x04)
        #expect(data[2] & 0x01 == 0x01)
        let decoded = try SitBreakBLEProtocol.decodeStatus(data)
        #expect(decoded == payload)
        #expect(decoded.companionLabel == "Microphone in use 0:12")
        #expect(!decoded.countsDownLocally)
        #expect(decoded.remaining(at: Date().addingTimeInterval(100)) == 12)
    }

    @Test func legacyDimByteStillMeansABreak() throws {
        var data = SitBreakBLEProtocol.encodeStatus(StatusPayload(phase: .activeBreak, breakID: 99))
        #expect(data.count == 19)
        #expect(data[1] == 4)
        #expect(try SitBreakBLEProtocol.decodeStatus(data).breakID == 99)
        data[1] = 3
        let decoded = try SitBreakBLEProtocol.decodeStatus(data)
        #expect(decoded.state == "activeBreak")
        #expect(decoded.companionLabel == "On a break")
    }

    @Test(arguments: [
        (StatusPayload(phase: .idle), "Idle"),
        (StatusPayload(phase: .activeBreak), "On a break"),
        (StatusPayload(phase: .sitting, remainingSeconds: 60, paused: true), "Paused 1:00"),
    ])
    func statusLabels(payload: StatusPayload, expected: String) {
        #expect(payload.companionLabel == expected)
    }

    @Test func countdownUsesAdvertisedStart() {
        let start: TimeInterval = 1_700_000_000
        let payload = StatusPayload(
            phase: .sitting,
            remainingSeconds: 1_800,
            startedAt: start,
            sitDuration: 1_800
        )
        let later = Date(timeIntervalSince1970: start + 90)
        #expect(payload.remaining(at: later) == 1_710)
        #expect(payload.companionLabel(at: later) == "Sitting 28:30")
        #expect(payload.countsDownLocally)

        var paused = payload
        paused.paused = true
        paused.remainingSeconds = 1_000
        #expect(paused.remaining(at: later) == 1_000)
        #expect(paused.companionLabel(at: later) == "Paused 16:40")
        #expect(!paused.countsDownLocally)
    }

    @Test func statusWithoutStartTimeStaysFrozen() throws {
        let payload = StatusPayload(
            phase: .sitting,
            remainingSeconds: 84,
            stepTarget: 150,
            liveSteps: 12
        )
        let decoded = try SitBreakBLEProtocol.decodeStatus(SitBreakBLEProtocol.encodeStatus(payload))
        #expect(decoded.startedAt == nil)
        #expect(decoded.sitDuration == 1_800)
        #expect(decoded.liveSteps == 12)
        #expect(decoded.remaining(at: Date()) == 84)
        #expect(!decoded.countsDownLocally)
        #expect(decoded.breakID == 0)
    }

    @Test func rejectsOldStatusWithoutBreakID() {
        let data = SitBreakBLEProtocol.encodeStatus(StatusPayload(phase: .activeBreak, breakID: 7))
        #expect(throws: SitBreakBLEProtocol.CodecError.self) {
            try SitBreakBLEProtocol.decodeStatus(Data(data.prefix(17)))
        }
    }

    @Test func commandPacketsAreSmall() throws {
        let start = SitBreakBLEProtocol.encodeStart(.init())
        #expect(Array(start) == [2])
        #expect(try SitBreakBLEProtocol.decodeStart(start).command == "START")

        let end = SitBreakBLEProtocol.encodeEnd()
        #expect(Array(end) == [5])
        #expect(throws: Never.self) {
            try SitBreakBLEProtocol.decodeEnd(end)
        }

        let steps = SitBreakBLEProtocol.encodeSteps(1500)
        #expect(Array(steps) == [6, 220, 5])
        #expect(try SitBreakBLEProtocol.decodeSteps(steps) == 1500)

        let config = SitBreakBLEProtocol.ConfigPayload(stepTarget: 200, aptResetEnabled: false)
        let encodedConfig = SitBreakBLEProtocol.encodeConfig(config)
        #expect(encodedConfig.count == 4)
        let decoded = try SitBreakBLEProtocol.decodeConfig(encodedConfig)
        #expect(decoded == config)
        #expect(decoded.command == "CONFIG")

        let full = SitBreakBLEProtocol.ConfigPayload(
            stepTarget: 150,
            aptResetEnabled: true,
            sitDurationMinutes: 45,
            holdForMicrophone: false,
            showLiveActivity: true
        )
        let encodedFull = SitBreakBLEProtocol.encodeConfig(full)
        #expect(encodedFull.count == 5)
        #expect(try SitBreakBLEProtocol.decodeConfig(encodedFull) == full)
    }

    @Test func packetsFitDefaultATTPayload() {
        let status = SitBreakBLEProtocol.encodeStatus(StatusPayload(phase: .activeBreak, breakID: 99))
        let unlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 150, aptResetCompleted: true, breakID: 99))
        #expect(status.count == 19)
        #expect(unlock.count == 6)
        #expect(status.count <= 20)
        #expect(unlock.count <= 20)
        #expect(SitBreakBLEProtocol.encodeStart(.init()).count <= 20)
        #expect(SitBreakBLEProtocol.encodeEnd().count <= 20)
        #expect(SitBreakBLEProtocol.encodeSteps(150).count <= 20)
    }

    @Test(arguments: [
        TruncatedPacket.unlock(Data([0x53, 0x42])),
        TruncatedPacket.unlock(Data([3, 1, 0, 0])),
        TruncatedPacket.status(Data([1])),
        TruncatedPacket.status(Data(repeating: 1, count: 17)),
        TruncatedPacket.steps(Data([6, 1])),
        TruncatedPacket.end(Data([2])),
    ])
    func rejectsTruncatedPackets(_ packet: TruncatedPacket) {
        #expect(throws: SitBreakBLEProtocol.CodecError.self) {
            try packet.decode()
        }
    }

    @Test func rejectsUnlockDecodedAsStatus() {
        let unlock = SitBreakBLEProtocol.encodeUnlock(.unlock(steps: 1, aptResetCompleted: false))
        #expect(throws: SitBreakBLEProtocol.CodecError.self) {
            try SitBreakBLEProtocol.decodeStatus(unlock)
        }
    }

    @Test func showLiveActivityHideBitRoundTripsWithoutGrowingPackets() throws {
        let hidden = StatusPayload(
            phase: .sitting,
            remainingSeconds: 30,
            showLiveActivity: false
        )
        let hiddenData = SitBreakBLEProtocol.encodeStatus(hidden)
        #expect(hiddenData.count == 19)
        #expect(hiddenData[2] & 0x10 == 0x10)
        #expect(try SitBreakBLEProtocol.decodeStatus(hiddenData).showLiveActivity == false)

        let shown = StatusPayload(phase: .sitting, remainingSeconds: 30)
        let shownData = SitBreakBLEProtocol.encodeStatus(shown)
        #expect(shownData.count == 19)
        #expect(shownData[2] & 0x10 == 0)
        #expect(try SitBreakBLEProtocol.decodeStatus(shownData).showLiveActivity)

        var legacy = shownData
        legacy[2] = legacy[2] & ~0x10
        #expect(try SitBreakBLEProtocol.decodeStatus(legacy).showLiveActivity)

        let hideConfig = SitBreakBLEProtocol.ConfigPayload(
            stepTarget: 150,
            aptResetEnabled: true,
            sitDurationMinutes: 30,
            holdForMicrophone: true,
            showLiveActivity: false
        )
        let hideBytes = SitBreakBLEProtocol.encodeConfig(hideConfig)
        #expect(hideBytes.count == 5)
        #expect(hideBytes[3] & 0x04 == 0x04)
        #expect(try SitBreakBLEProtocol.decodeConfig(hideBytes) == hideConfig)

        let shownConfig = SitBreakBLEProtocol.ConfigPayload(
            stepTarget: 150,
            aptResetEnabled: true,
            sitDurationMinutes: 30,
            holdForMicrophone: true,
            showLiveActivity: true
        )
        let shownBytes = SitBreakBLEProtocol.encodeConfig(shownConfig)
        #expect(shownBytes.count == 5)
        #expect(shownBytes[3] & 0x04 == 0)
        #expect(shownBytes[3] & 0x02 == 0x02)
        #expect(try SitBreakBLEProtocol.decodeConfig(shownBytes) == shownConfig)

        // Watch-sized CONFIG must not publish the hide bit even if 0x04 is set.
        let watchSized = Data([SitBreakBLEProtocol.Kind.config.rawValue, 150, 0, 0x01 | 0x04])
        let watchDecoded = try SitBreakBLEProtocol.decodeConfig(watchSized)
        #expect(watchDecoded.showLiveActivity == nil)
        #expect(watchDecoded.holdForMicrophone == nil)
        #expect(watchDecoded.sitDurationMinutes == nil)
    }

    @Test func holdForMicrophoneFlagRoundTrips() throws {
        let payload = StatusPayload(
            phase: .sitting,
            remainingSeconds: 30,
            holdForMicrophone: false
        )
        let data = SitBreakBLEProtocol.encodeStatus(payload)
        #expect(data[2] & 0x08 == 0)
        let decoded = try SitBreakBLEProtocol.decodeStatus(data)
        #expect(!decoded.holdForMicrophone)
        #expect(StatusPayload(phase: .skipped).companionLabel == "Skipped")
        #expect(StatusPayload(phase: .approachingLock, remainingSeconds: 90).companionLabel.hasPrefix("Sitting"))
    }

    @Test func decodeConfigRejectsWrongKindAndLength() {
        #expect(throws: SitBreakBLEProtocol.CodecError.self) {
            try SitBreakBLEProtocol.decodeConfig(Data([4, 1, 0]))
        }
        #expect(throws: SitBreakBLEProtocol.CodecError.self) {
            try SitBreakBLEProtocol.decodeConfig(Data([2, 1, 0, 0]))
        }
        #expect(throws: SitBreakBLEProtocol.CodecError.self) {
            try SitBreakBLEProtocol.decodeStart(Data([5]))
        }
    }

    @Test func stableUUIDsMatchWatchCompanion() {
        #expect(SitBreakBLEProtocol.serviceUUIDString == "A15B1701-5B17-4AE0-9A4E-53495442524B")
        #expect(SitBreakBLEProtocol.unlockCharacteristicUUIDString == "A15B1702-5B17-4AE0-9A4E-53495442524B")
        #expect(SitBreakBLEProtocol.statusCharacteristicUUIDString == "A15B1703-5B17-4AE0-9A4E-53495442524B")
        #expect(SitBreakBLEProtocol.serviceUUID.uuidString == SitBreakBLEProtocol.serviceUUIDString)
        #expect(SitBreakBLEProtocol.unlockCharacteristicUUID.uuidString == SitBreakBLEProtocol.unlockCharacteristicUUIDString)
        #expect(SitBreakBLEProtocol.statusCharacteristicUUID.uuidString == SitBreakBLEProtocol.statusCharacteristicUUIDString)
        #expect(SitBreakBLEProtocol.protocolVersion == 3)
        #expect(SitBreakBLEProtocol.identityCharacteristicUUIDString == "A15B1704-5B17-4AE0-9A4E-53495442524B")
        #expect(SitBreakBLEProtocol.challengeCharacteristicUUIDString == "A15B1705-5B17-4AE0-9A4E-53495442524B")
        #expect(SitBreakBLEProtocol.pairingCharacteristicUUIDString == "A15B1706-5B17-4AE0-9A4E-53495442524B")
    }
}

enum TruncatedPacket: Sendable {
    case unlock(Data)
    case status(Data)
    case steps(Data)
    case end(Data)

    func decode() throws {
        switch self {
        case .unlock(let data):
            _ = try SitBreakBLEProtocol.decodeUnlock(data)
        case .status(let data):
            _ = try SitBreakBLEProtocol.decodeStatus(data)
        case .steps(let data):
            _ = try SitBreakBLEProtocol.decodeSteps(data)
        case .end(let data):
            try SitBreakBLEProtocol.decodeEnd(data)
        }
    }
}
