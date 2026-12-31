import UIKit

/// iOS posture-timer background task. Watch has no equivalent.
@MainActor
struct BreakSessionBackgroundHold {
    private var id: UIBackgroundTaskIdentifier = .invalid

    mutating func begin(named name: String, expiration: @escaping @MainActor () -> Void) {
        guard id == .invalid else { return }
        id = UIApplication.shared.beginBackgroundTask(withName: name) {
            Task { @MainActor in
                expiration()
            }
        }
    }

    mutating func end() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
