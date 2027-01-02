import ActivityKit
import Foundation
import SitBreakCore

/// Starts, updates, and ends the iPhone Live Activity. The Watch and the Mac do not use it.
@MainActor
enum PhoneLiveActivity {
    private static var current: Activity<BreakActivityAttributes>?
    private static var lastRequested: LiveActivityCommand?
    private static var hasRequested = false
    private static var chain: Task<Void, Never>?

    /// `.end` is a no-op when nothing is showing. The mapper sends `.end` when
    /// Show Live Activity is off, so this never requests a new activity in that case.
    static func sync(_ command: LiveActivityCommand) {
        if case .keep = command {
            return
        }
        if hasRequested, command == lastRequested {
            return
        }
        hasRequested = true
        lastRequested = command
        let previous = chain
        chain = Task { @MainActor in
            await previous?.value
            await apply(command)
        }
    }

    private static func apply(_ command: LiveActivityCommand) async {
        switch command {
        case .keep:
            return
        case .end:
            await endAll()
        case .show(let state):
            await present(state)
        }
    }

    private static func present(_ state: LiveActivityContent) async {
        let live = liveActivities()
        if current == nil || !live.contains(where: { $0.id == current?.id }) {
            current = live.first
        }
        let keepID = current?.id
        for activity in live where activity.id != keepID {
            await end(activity)
        }
        let content = ActivityContent(state: state, staleDate: state.countsDown ? state.rangeEnd : nil)
        if let activity = current, activity.activityState == .active || activity.activityState == .stale {
            await update(activity, content: content)
            return
        }
        do {
            current = try Activity.request(
                attributes: BreakActivityAttributes(),
                content: content,
                pushType: nil
            )
        } catch {
            current = nil
            hasRequested = false
            lastRequested = nil
        }
    }

    private static func endAll() async {
        let live = liveActivities()
        current = nil
        for activity in live {
            await end(activity)
        }
    }

    private static func end(_ activity: sending Activity<BreakActivityAttributes>) async {
        await activity.end(nil, dismissalPolicy: .immediate)
    }

    private static func update(
        _ activity: sending Activity<BreakActivityAttributes>,
        content: ActivityContent<BreakActivityAttributes.ContentState>
    ) async {
        await activity.update(content)
    }

    private static func liveActivities() -> [Activity<BreakActivityAttributes>] {
        Activity<BreakActivityAttributes>.activities.filter { activity in
            activity.activityState == .active || activity.activityState == .stale
        }
    }
}
