import Foundation

/// CoreBluetooth / WatchKit callbacks are scheduled on the main queue in this app.
/// Hop into the main actor without capturing non-Sendable CB/WK objects across a `Task`.
/// The closure returns nothing so the hop does not have to send a result back.
public enum SitBreakMainQueue {
    public static func assumeIsolated(_ body: @MainActor () -> Void) {
        MainActor.assumeIsolated(body)
    }
}
