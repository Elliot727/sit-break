import Foundation

extension SitBreakBLEProtocol {
    public struct UnlockPayload: Codable, Equatable, Sendable {
        public var command: String
        public var steps: Int
        public var aptResetCompleted: Bool
        /// Mac-issued 16-bit id for the lock this write is finishing. The Mac rejects 0.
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
        /// Nil in a 4-byte config. The Mac leaves the Live Activity switch alone.
        public var showLiveActivity: Bool?

        public init(
            stepTarget: Int,
            aptResetEnabled: Bool,
            sitDurationMinutes: Int? = nil,
            holdForMicrophone: Bool? = nil,
            showLiveActivity: Bool? = nil
        ) {
            self.command = SitBreakBLEProtocol.configCommand
            self.stepTarget = stepTarget
            self.aptResetEnabled = aptResetEnabled
            self.sitDurationMinutes = sitDurationMinutes
            self.holdForMicrophone = holdForMicrophone
            self.showLiveActivity = showLiveActivity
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
        /// Shared Live Activity switch. Default on. Wire as status flags `0x10` hide bit.
        public var showLiveActivity: Bool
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
            showLiveActivity: Bool = true,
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
            self.showLiveActivity = showLiveActivity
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
            showLiveActivity: Bool = true,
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
                showLiveActivity: showLiveActivity,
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
}
