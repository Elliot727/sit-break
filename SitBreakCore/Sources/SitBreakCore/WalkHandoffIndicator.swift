import Foundation

/// Copy and SF Symbol for who is counting this walk. Phone UI and Live Activity only.
public struct WalkHandoffIndicator: Codable, Hashable, Sendable {
    public var label: String
    public var symbol: String

    public init(label: String, symbol: String) {
        self.label = label
        self.symbol = symbol
    }
}

/// Maps `WalkOwner` to phone / Live Activity copy. Watch UI is out of scope.
public enum WalkHandoffPresentation {
    /// Shown on the iPhone while the Watch owns the walk. Phone-owned walks stay unmarked.
    public static func phoneBreak(_ owner: WalkOwner) -> WalkHandoffIndicator? {
        switch owner {
        case .watch:
            return WalkHandoffIndicator(label: "Counting on Watch", symbol: "applewatch")
        case .phone:
            return nil
        }
    }
}
