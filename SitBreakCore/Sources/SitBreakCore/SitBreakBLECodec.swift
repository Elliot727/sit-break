import Foundation

extension SitBreakBLEProtocol {
    public static func encodeUnlock(_ payload: UnlockPayload) -> Data {
        var data = Data([
            Kind.unlock.rawValue,
            UInt8(clamping: payload.steps & 0xFF),
            UInt8(clamping: (payload.steps >> 8) & 0xFF),
            payload.aptResetCompleted ? 1 : 0,
        ])
        data.append(contentsOf: le16(Int(payload.breakID)))
        return data
    }

    public static func decodeUnlock(_ data: Data) throws -> UnlockPayload {
        guard data.count == 6, data[0] == Kind.unlock.rawValue else {
            throw CodecError.malformed
        }
        return UnlockPayload(
            steps: Int(u16(data, 1)),
            aptResetCompleted: data[3] == 1,
            breakID: UInt32(u16(data, 4))
        )
    }

    public static func encodeStatus(_ payload: StatusPayload) -> Data {
        let phase = SitBreakPhase(rawValue: payload.state) ?? .idle
        var flags: UInt8 = 0
        if payload.paused { flags |= 0x01 }
        if payload.aptResetEnabled { flags |= 0x02 }
        if payload.microphoneInUse { flags |= 0x04 }
        if payload.holdForMicrophone { flags |= 0x08 }
        // Hide bit. Unset keeps today's default (show) for packets from older Macs.
        if !payload.showLiveActivity { flags |= 0x10 }
        let started = Int((payload.startedAt ?? 0).rounded())
        var data = Data(capacity: 19)
        data.append(Kind.status.rawValue)
        data.append(wire(phase))
        data.append(flags)
        data.append(contentsOf: le16(payload.remainingSeconds))
        data.append(contentsOf: le16(payload.stepTarget))
        data.append(contentsOf: le16(payload.liveSteps))
        data.append(contentsOf: le32(Int(payload.sitDuration.rounded())))
        data.append(contentsOf: le32(started))
        data.append(contentsOf: le16(Int(payload.breakID)))
        return data
    }

    public static func decodeStatus(_ data: Data) throws -> StatusPayload {
        guard data.count == 19, data[0] == Kind.status.rawValue else {
            throw CodecError.malformed
        }
        let phase = phase(from: data[1]) ?? .idle
        let flags = data[2]
        let started = u32(data, 13)
        return StatusPayload(
            phase: phase,
            remainingSeconds: Int(u16(data, 3)),
            paused: flags & 0x01 != 0,
            microphoneInUse: flags & 0x04 != 0,
            holdForMicrophone: flags & 0x08 != 0,
            showLiveActivity: flags & 0x10 == 0,
            stepTarget: Int(u16(data, 5)),
            aptResetEnabled: flags & 0x02 != 0,
            liveSteps: Int(u16(data, 7)),
            startedAt: started == 0 ? nil : TimeInterval(started),
            sitDuration: TimeInterval(u32(data, 9)),
            breakID: UInt32(u16(data, 17))
        )
    }

    public static func encodeConfig(_ payload: ConfigPayload) -> Data {
        var flags: UInt8 = payload.aptResetEnabled ? 0x01 : 0
        if payload.holdForMicrophone == true { flags |= 0x02 }
        if payload.showLiveActivity == false { flags |= 0x04 }
        var data = Data([
            Kind.config.rawValue,
            UInt8(clamping: payload.stepTarget & 0xFF),
            UInt8(clamping: (payload.stepTarget >> 8) & 0xFF),
            flags,
        ])
        if let minutes = payload.sitDurationMinutes {
            data.append(UInt8(clamping: minutes))
        }
        return data
    }

    public static func decodeConfig(_ data: Data) throws -> ConfigPayload {
        guard (data.count == 4 || data.count == 5), data[0] == Kind.config.rawValue else {
            throw CodecError.malformed
        }
        let flags = data[3]
        let full = data.count == 5
        return ConfigPayload(
            stepTarget: Int(u16(data, 1)),
            aptResetEnabled: full ? flags & 0x01 != 0 : flags == 1,
            sitDurationMinutes: full ? Int(data[4]) : nil,
            holdForMicrophone: full ? flags & 0x02 != 0 : nil,
            showLiveActivity: full ? flags & 0x04 == 0 : nil
        )
    }

    public static func encodeStart(_ payload: StartPayload) -> Data {
        Data([Kind.start.rawValue])
    }

    public static func decodeStart(_ data: Data) throws -> StartPayload {
        guard data.count == 1, data[0] == Kind.start.rawValue else { throw CodecError.malformed }
        return StartPayload()
    }

    public static func encodeEnd() -> Data {
        Data([Kind.end.rawValue])
    }

    public static func decodeEnd(_ data: Data) throws {
        guard data.count == 1, data[0] == Kind.end.rawValue else { throw CodecError.malformed }
    }

    public static func encodeSteps(_ count: Int) -> Data {
        Data([
            Kind.steps.rawValue,
            UInt8(clamping: count & 0xFF),
            UInt8(clamping: (count >> 8) & 0xFF),
        ])
    }

    public static func decodeSteps(_ data: Data) throws -> Int {
        guard data.count == 3, data[0] == Kind.steps.rawValue else { throw CodecError.malformed }
        return Int(u16(data, 1))
    }

    public enum CodecError: Error, Equatable {
        case malformed
        case replayed
    }

    private static func wire(_ phase: SitBreakPhase) -> UInt8 {
        switch phase {
        case .idle: return 0
        case .sitting: return 1
        case .approachingLock: return 2
        case .activeBreak: return 4
        case .skipped: return 5
        }
    }

    private static func phase(from wire: UInt8) -> SitBreakPhase? {
        switch wire {
        case 0: return .idle
        case 1: return .sitting
        case 2: return .approachingLock
        // 3 was the 60-second dim. An old packet still means a break.
        case 3, 4: return .activeBreak
        case 5: return .skipped
        default: return nil
        }
    }

    private static func le16(_ value: Int) -> [UInt8] {
        let clamped = UInt16(clamping: max(0, value))
        return [UInt8(clamped & 0xFF), UInt8((clamped >> 8) & 0xFF)]
    }

    private static func le32(_ value: Int) -> [UInt8] {
        let clamped = UInt32(clamping: max(0, value))
        return [
            UInt8(clamped & 0xFF),
            UInt8((clamped >> 8) & 0xFF),
            UInt8((clamped >> 16) & 0xFF),
            UInt8((clamped >> 24) & 0xFF),
        ]
    }

    private static func u16(_ data: Data, _ offset: Int) -> UInt16 {
        UInt16(data[offset]) | (UInt16(data[offset + 1]) << 8)
    }

    private static func u32(_ data: Data, _ offset: Int) -> UInt32 {
        UInt32(data[offset])
            | (UInt32(data[offset + 1]) << 8)
            | (UInt32(data[offset + 2]) << 16)
            | (UInt32(data[offset + 3]) << 24)
    }
}
