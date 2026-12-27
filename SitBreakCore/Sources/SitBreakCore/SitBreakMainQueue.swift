import Foundation

/// CoreBluetooth / WatchKit callbacks are scheduled on the main queue in this app.
/// Hop into the main actor without capturing non-Sendable CB/WK objects across a `Task`.
public enum SitBreakMainQueue {
    @discardableResult
    public static func assumeIsolated<T>(_ body: @MainActor () throws -> T) rethrows -> T {
        try MainActor.assumeIsolated(body)
    }
}
