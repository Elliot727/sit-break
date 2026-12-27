import WatchKit

/// Finishes watchOS background tasks. SwiftUI has no replacement for this callback.
final class WatchAppDelegate: NSObject, WKApplicationDelegate {
    func handle(_ backgroundTasks: Set<WKRefreshBackgroundTask>) {
        backgroundTasks.forEach { $0.setTaskCompletedWithSnapshot(false) }
    }
}
