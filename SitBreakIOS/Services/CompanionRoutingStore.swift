import Foundation
import SitBreakCore

/// Loads and persists `CompanionBreakRouting`. The Core type already owns the id rules.
@MainActor
struct CompanionRoutingStore {
    private(set) var routing: CompanionBreakRouting

    static func load() -> CompanionRoutingStore {
        CompanionRoutingStore(routing: .load())
    }

    @discardableResult
    mutating func update<T>(_ mutate: (inout CompanionBreakRouting) -> T) -> T {
        let result = mutate(&routing)
        routing.save()
        return result
    }
}
