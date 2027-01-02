import Foundation

enum SecureCompare {
    static func equal(_ a: Data, _ b: Data) -> Bool {
        guard a.count == b.count else { return false }
        // Data slices are not indexed from zero. `a[0]` traps on a commitment.
        var diff: UInt8 = 0
        for (left, right) in zip(a, b) {
            diff |= left ^ right
        }
        return diff == 0
    }
}
