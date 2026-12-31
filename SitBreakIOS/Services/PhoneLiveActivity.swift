import ActivityKit
import Foundation
import SitBreakCore

/// Starts, updates, and ends the iPhone Live Activity. The Watch and the Mac do not use it.
@MainActor
enum PhoneLiveActivity {
    private static var current: Activity<BreakActivityAttributes>?
    private static var lastRequested: BreakActivityAttributes.ContentState?
    private static var hasRequested = false
    private static var chain: Task<Void, Never>?

    static func sync(_ state: BreakActivityAttributes.ContentState?) {
        if hasRequested, state == lastRequested {
            return
        }
        hasRequested = true
        lastRequested = state
        let previous = chain
        chain = Task { @MainActor in
            await previous?.value
            await apply(state)
        }
    }

    private static func apply(_ state: BreakActivityAttributes.ContentState?) async {
        if current == nil {
            current = Activity<BreakActivityAttributes>.activities.first { activity in
                activity.activityState == .active || activity.activityState == .stale
            }
        }
        guard let state else {
            await endCurrent()
            return
        }
        let content = ActivityContent(state: state, staleDate: state.countsDown ? state.rangeEnd : nil)
        if let activity = current, activity.activityState == .active || activity.activityState == .stale {
            // `update` is not isolated to the main actor.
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
        }
    }

    private static func endCurrent() async {
        guard let activity = current else { return }
        current = nil
        nonisolated(unsafe) let send = activity
        await send.end(nil, dismissalPolicy: .immediate)
    }
}
