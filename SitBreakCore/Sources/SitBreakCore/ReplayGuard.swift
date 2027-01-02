import Foundation

/// Accepts strictly increasing counters for one connection nonce.
public struct ReplayGuard: Equatable, Sendable {
    public private(set) var lastCounter: UInt32?

    public init(lastCounter: UInt32? = nil) {
        self.lastCounter = lastCounter
    }

    public mutating func accept(_ counter: UInt32) -> Bool {
        if let lastCounter, counter <= lastCounter {
            return false
        }
        lastCounter = counter
        return true
    }
}
