import Foundation
import SitBreakCore

/// Phone application-context payload the Watch can apply after a WatchConnectivity hop.
struct WatchBreakContext: Sendable {
    static let staleLimit: TimeInterval = WatchConnectivityFreshness.staleLimit

    var envelope: WatchConnectivityEnvelope

    var event: String? { envelope.event }
    var sentAt: Double { envelope.sentAt }
    var breakID: Int { envelope.breakID }
    var stepTarget: Int? { envelope.stepTarget }
    var dueAt: Double? { envelope.dueAt }
    var walkOwner: WalkOwner? { envelope.walkOwner }
    var pairedMacID: String? { envelope.pairedMacID }
    var pairedSecret: String? { envelope.pairedSecret }
    var pairedEpoch: Int? { envelope.pairedEpoch }

    nonisolated static func from(_ context: [String: Any]) -> WatchBreakContext {
        WatchBreakContext(
            envelope: WatchConnectivityEnvelope(
                event: context["event"] as? String,
                sentAt: context["sentAt"] as? Double ?? 0,
                breakID: context["breakID"] as? Int ?? 0,
                stepTarget: context["stepTarget"] as? Int,
                dueAt: context["dueAt"] as? Double,
                walkOwner: WalkOwner(rawValue: context["walkOwner"] as? String ?? ""),
                pairedMacID: context["pairedMacID"] as? String,
                pairedSecret: context["pairedSecret"] as? String,
                pairedEpoch: context["pairedEpoch"] as? Int
            )
        )
    }

    func age(at now: Date = Date()) -> TimeInterval {
        envelope.age(at: now)
    }

    var age: TimeInterval {
        envelope.age()
    }

    static func isFresh(_ sentAt: Double, now: Date = Date()) -> Bool {
        WatchConnectivityFreshness.isFresh(sentAt: sentAt, now: now)
    }
}
