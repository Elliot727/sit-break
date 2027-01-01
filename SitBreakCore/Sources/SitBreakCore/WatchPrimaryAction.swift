import Foundation

/// Double-tap primary action on the Watch. Never skip, retry, or dismiss.
public enum WatchPrimaryAction: Equatable, Sendable {
    /// Idle: start the walk when a break is due or can be started.
    case startWalk
    /// Posture screen: start the 30-second reset. Not skip.
    case startPosture
}

/// Visible Watch controls. At most one per screen is the primary action.
public enum WatchPrimaryControl: Equatable, Sendable {
    case startBreak
    case startPosture
    case skipPosture
    case retryUnlock
    case done
}

/// Which Watch control, if any, receives watchOS 11 `.handGestureShortcut(.primaryAction)`.
public enum WatchPrimaryActionPolicy {
    /// `postureAwaitingStart` is true only while the posture screen is up and the 30s clock has not started.
    public static func resolve(
        phase: CompanionBreakPhase,
        canStartBreak: Bool,
        microphoneInUse: Bool,
        postureAwaitingStart: Bool
    ) -> WatchPrimaryAction? {
        switch phase {
        case .idle:
            guard canStartBreak, !microphoneInUse else { return nil }
            return .startWalk
        case .aptReset:
            return postureAwaitingStart ? .startPosture : nil
        case .walking, .sending, .complete:
            return nil
        }
    }

    public static func isPrimary(_ control: WatchPrimaryControl, for action: WatchPrimaryAction?) -> Bool {
        switch (control, action) {
        case (.startBreak, .startWalk): true
        case (.startPosture, .startPosture): true
        default: false
        }
    }
}
