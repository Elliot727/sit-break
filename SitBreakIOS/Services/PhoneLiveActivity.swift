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
            nonisolated(unsafe) let send = activity
            await send.end(nil, dismissalPolicy: .immediate)
        }
        let content = ActivityContent(state: state, staleDate: state.countsDown ? state.rangeEnd : nil)
        if let activity = current, activity.activityState == .active || activity.activityState == .stale {
            nonisolated(unsafe) let send = activity
            await send.update(content)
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
            nonisolated(unsafe) let send = activity
            await send.end(nil, dismissalPolicy: .immediate)
        }
    }

    private static func liveActivities() -> [Activity<BreakActivityAttributes>] {
        Activity<BreakActivityAttributes>.activities.filter { activity in
            activity.activityState == .active || activity.activityState == .stale
        }
    }
}
