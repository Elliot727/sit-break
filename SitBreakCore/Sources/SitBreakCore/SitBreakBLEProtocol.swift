import Foundation

/// Shared CoreBluetooth identifiers and a compact binary codec.
/// Import CoreBluetooth only in the Mac, iPhone, and Watch apps.
///
/// Stable UUIDs (SitBreak v1, locked with the Watch companion — do not change):
/// - Service: `A15B1701-5B17-4AE0-9A4E-53495442524B`
/// - Command characteristic (companions write): `A15B1702-5B17-4AE0-9A4E-53495442524B`
/// - Status characteristic (Mac notifies): `A15B1703-5B17-4AE0-9A4E-53495442524B`
///
/// Every packet starts with a kind byte: status 1, start 2, unlock 3, config 4, end 5, steps 6.
/// Default ATT MTU is 23, minus 3 bytes of opcode and handle, so a value is at most 20 bytes.
/// Status is 19 bytes (17 plus a little-endian `UInt16 breakID`). While the sit clock is running
/// it carries `startedAt` (unix seconds). Companions compute the countdown from that anchor.
/// `liveSteps` is the walking progress the other companion should show.
/// Unlock is 6 bytes (4 plus `UInt16 breakID`). A delayed unlock must name the Mac's current break.
public enum SitBreakBLEProtocol {
    public static let serviceUUIDString = "A15B1701-5B17-4AE0-9A4E-53495442524B"
    public static let unlockCharacteristicUUIDString = "A15B1702-5B17-4AE0-9A4E-53495442524B"
    public static let statusCharacteristicUUIDString = "A15B1703-5B17-4AE0-9A4E-53495442524B"

    /// SitBreak GATT service advertised by the Mac while a break is active.
    public static let serviceUUID = UUID(uuidString: serviceUUIDString)!
    /// Watch writes an `UnlockPayload` here (`CBCharacteristicWriteWithResponse`).
    public static let unlockCharacteristicUUID = UUID(uuidString: unlockCharacteristicUUIDString)!
    /// Mac may notify lock/break status; Watch reads while the app is open.
    public static let statusCharacteristicUUID = UUID(uuidString: statusCharacteristicUUIDString)!

    public static let unlockCommand = "UNLOCK"
    public static let configCommand = "CONFIG"
    public static let startCommand = "START"

    public struct UnlockPayload: Codable, Equatable, Sendable {
        public var command: String
        public var steps: Int
        public var aptResetCompleted: Bool
        /// Mac-issued 16-bit id for the lock this write is finishing. 0 is a legacy packet.
        public var breakID: UInt32

        public init(
            command: String = SitBreakBLEProtocol.unlockCommand,
            steps: Int,
            aptResetCompleted: Bool,
            breakID: UInt32 = 0
        ) {
            self.command = command
            self.steps = steps
            self.aptResetCompleted = aptResetCompleted
            self.breakID = breakID
        }

        public static func unlock(steps: Int, aptResetCompleted: Bool, breakID: UInt32 = 0) -> UnlockPayload {
            UnlockPayload(steps: steps, aptResetCompleted: aptResetCompleted, breakID: breakID)
        }
    }

    public struct ConfigPayload: Codable, Equatable, Sendable {
        public var command: String
        public var stepTarget: Int
        public var aptResetEnabled: Bool
        /// Nil in a 4-byte config. The Mac leaves its sit length alone.
        public var sitDurationMinutes: Int?
        /// Nil in a 4-byte config. The Mac leaves the microphone hold alone.
        public var holdForMicrophone: Bool?

        public init(
            stepTarget: Int,
            aptResetEnabled: Bool,
            sitDurationMinutes: Int? = nil,
            holdForMicrophone: Bool? = nil
        ) {
            self.command = SitBreakBLEProtocol.configCommand
            self.stepTarget = stepTarget
            self.aptResetEnabled = aptResetEnabled
            self.sitDurationMinutes = sitDurationMinutes
            self.holdForMicrophone = holdForMicrophone
        }
    }

    public struct StartPayload: Codable, Equatable, Sendable {
        public var command: String

        public init() {
            self.command = SitBreakBLEProtocol.startCommand
        }
    }

    public struct StatusPayload: Equatable, Sendable {
        public var state: String
        /// Frozen snapshot. While `startedAt` is set and the session is not paused,
        /// companions ignore this and compute remaining time from the anchor.
        public var remainingSeconds: Int
        public var paused: Bool
        /// Another app is capturing the microphone, so the break is held.
        /// Carried in the existing flags byte. Break id is extra bytes after that.
        public var microphoneInUse: Bool
        /// The Mac menu switch. Separate from `microphoneInUse`, which is only the live hold.
        public var holdForMicrophone: Bool
        public var stepTarget: Int
        public var aptResetEnabled: Bool
        /// Steps the walker has reported. The other companion shows this count.
        public var liveSteps: Int
        /// Unix seconds when the current sit segment effectively began.
        /// Nil while paused, idle, or on a break, so the companion holds the snapshot.
        public var startedAt: TimeInterval?
        public var sitDuration: TimeInterval
        /// Mac-issued id for the current or just-finished lock. 0 if none yet.
        public var breakID: UInt32

        public init(
            state: String,
            remainingSeconds: Int = 0,
            paused: Bool = false,
            microphoneInUse: Bool = false,
            holdForMicrophone: Bool = true,
            stepTarget: Int = 150,
            aptResetEnabled: Bool = true,
            liveSteps: Int = 0,
            startedAt: TimeInterval? = nil,
            sitDuration: TimeInterval = 30 * 60,
            breakID: UInt32 = 0
        ) {
            self.state = state
            self.remainingSeconds = remainingSeconds
            self.paused = paused
            self.microphoneInUse = microphoneInUse
            self.holdForMicrophone = holdForMicrophone
            self.stepTarget = stepTarget
            self.aptResetEnabled = aptResetEnabled
            self.liveSteps = liveSteps
            self.startedAt = startedAt
            self.sitDuration = sitDuration
            self.breakID = breakID
        }

        public init(
            phase: SitBreakPhase,
            remainingSeconds: Int = 0,
            paused: Bool = false,
            microphoneInUse: Bool = false,
            holdForMicrophone: Bool = true,
            stepTarget: Int = 150,
            aptResetEnabled: Bool = true,
            liveSteps: Int = 0,
            startedAt: TimeInterval? = nil,
            sitDuration: TimeInterval = 30 * 60,
            breakID: UInt32 = 0
        ) {
            self.init(
                state: phase.rawValue,
                remainingSeconds: remainingSeconds,
                paused: paused,
                microphoneInUse: microphoneInUse,
                holdForMicrophone: holdForMicrophone,
                stepTarget: stepTarget,
                aptResetEnabled: aptResetEnabled,
                liveSteps: liveSteps,
                startedAt: startedAt,
                sitDuration: sitDuration,
                breakID: breakID
            )
        }

        /// True while companions should tick the countdown on their own clock.
        public var countsDownLocally: Bool {
            guard startedAt != nil, !paused, !microphoneInUse else { return false }
            switch SitBreakPhase(rawValue: state) {
            case .sitting, .approachingLock:
                return true
            default:
                return false
            }
        }

        public func remaining(at now: Date) -> Int {
            guard !paused, !microphoneInUse, let startedAt else { return remainingSeconds }
            let elapsed = now.timeIntervalSince1970 - startedAt
            return max(0, Int((sitDuration - elapsed).rounded()))
        }

        /// Text the phone and watch show while they are connected to the Mac.
        public var companionLabel: String {
            companionLabel(at: Date())
        }

        public func companionLabel(at now: Date) -> String {
            let seconds = remaining(at: now)
            if microphoneInUse {
                return "Microphone in use \(Self.clockString(seconds))"
            }
            if paused {
                return "Paused \(Self.clockString(seconds))"
            }
            switch SitBreakPhase(rawValue: state) {
            case .sitting, .approachingLock:
                return "Sitting \(Self.clockString(seconds))"
            case .activeBreak:
                return "On a break"
            case .skipped:
                return "Skipped"
            case .idle, .none:
                return "Idle"
            }
        }

        private static func clockString(_ seconds: Int) -> String {
            let total = max(0, seconds)
            return String(format: "%d:%02d", total / 60, total % 60)
        }
    }

    public enum Kind: UInt8, Sendable {
        case status = 1
        case start = 2
        case unlock = 3
        case config = 4
        case end = 5
        case steps = 6
    }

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
        guard data.count == 4 || data.count == 6, data[0] == Kind.unlock.rawValue else {
            throw CodecError.malformed
        }
        return UnlockPayload(
            steps: Int(u16(data, 1)),
            aptResetCompleted: data[3] == 1,
            breakID: data.count == 6 ? UInt32(u16(data, 4)) : 0
        )
    }

    public static func encodeStatus(_ payload: StatusPayload) -> Data {
        let phase = SitBreakPhase(rawValue: payload.state) ?? .idle
        var flags: UInt8 = 0
        if payload.paused { flags |= 0x01 }
        if payload.aptResetEnabled { flags |= 0x02 }
        if payload.microphoneInUse { flags |= 0x04 }
        if payload.holdForMicrophone { flags |= 0x08 }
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
        guard data.count == 17 || data.count == 19, data[0] == Kind.status.rawValue else {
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
            stepTarget: Int(u16(data, 5)),
            aptResetEnabled: flags & 0x02 != 0,
            liveSteps: Int(u16(data, 7)),
            startedAt: started == 0 ? nil : TimeInterval(started),
            sitDuration: TimeInterval(u32(data, 9)),
            breakID: data.count == 19 ? UInt32(u16(data, 17)) : 0
        )
    }

    public static func encodeConfig(_ payload: ConfigPayload) -> Data {
        var flags: UInt8 = payload.aptResetEnabled ? 0x01 : 0
        if payload.holdForMicrophone == true { flags |= 0x02 }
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
            holdForMicrophone: full ? flags & 0x02 != 0 : nil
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

    public enum CodecError: Error {
        case malformed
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

public typealias UnlockPayload = SitBreakBLEProtocol.UnlockPayload
public typealias StatusPayload = SitBreakBLEProtocol.StatusPayload
