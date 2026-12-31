import Foundation

/// Phone application-context payload the Watch can apply after a WatchConnectivity hop.
struct WatchBreakContext: Sendable {
    static let staleLimit: TimeInterval = 20 * 60

    var event: String?
    var sentAt: Double
    var breakID: Int
    var stepTarget: Int?
    var dueAt: Double?

    nonisolated static func from(_ context: [String: Any]) -> WatchBreakContext {
        WatchBreakContext(
            event: context["event"] as? String,
            sentAt: context["sentAt"] as? Double ?? 0,
            breakID: context["breakID"] as? Int ?? 0,
            stepTarget: context["stepTarget"] as? Int,
            dueAt: context["dueAt"] as? Double
        )
    }

    var age: TimeInterval {
        sentAt > 0 ? Date().timeIntervalSince1970 - sentAt : TimeInterval.greatestFiniteMagnitude
    }

    static func isFresh(_ sentAt: Double, now: Date = Date()) -> Bool {
        guard sentAt > 0 else { return false }
        return now.timeIntervalSince1970 - sentAt <= staleLimit
    }
}
