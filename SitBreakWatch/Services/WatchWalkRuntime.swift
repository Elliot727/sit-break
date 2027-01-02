import Foundation
import HealthKit
import SitBreakCore

/// Keeps the Watch counting with the wrist down. A workout session can start
/// without a button tap; physical-therapy runtime is the fallback.
@MainActor
final class WatchWalkRuntime: NSObject, ExtendedRuntimeRunning, HKWorkoutSessionDelegate {
    private let therapy = ExtendedRuntimeController()
    private let store = HKHealthStore()
    private var workout: HKWorkoutSession?

    var onExpired: (() -> Void)? {
        didSet { therapy.onExpired = onExpired }
    }

    var isRunning: Bool {
        switch workout?.state {
        case .running, .prepared: true
        default: therapy.isRunning
        }
    }

    func startFromUserAction() {
        therapy.startFromUserAction()
        startWorkout()
    }

    func startInBackground() {
        therapy.startInBackground()
        startWorkout()
    }

    func invalidate() {
        endWorkout()
        therapy.invalidate()
    }

    private func startWorkout() {
        guard HKHealthStore.isHealthDataAvailable() else { return }
        switch workout?.state {
        case .running, .prepared:
            return
        default:
            break
        }
        let type = HKObjectType.workoutType()
        switch store.authorizationStatus(for: type) {
        case .sharingAuthorized:
            beginWorkout()
            return
        case .sharingDenied:
            return
        default:
            break
        }
        store.requestAuthorization(
            toShare: [type],
            read: [type],
            completion: Self.authHandler { [weak self] allowed in
                guard allowed else { return }
                self?.beginWorkout()
            }
        )
    }

    private func beginWorkout() {
        switch workout?.state {
        case .running, .prepared:
            return
        default:
            endWorkout()
        }
        let config = HKWorkoutConfiguration()
        config.activityType = .walking
        config.locationType = .indoor
        do {
            let session = try HKWorkoutSession(healthStore: store, configuration: config)
            session.delegate = self
            workout = session
            session.startActivity(with: Date())
        } catch {
            workout = nil
        }
    }

    private func endWorkout() {
        if let workout {
            switch workout.state {
            case .running, .prepared:
                workout.stopActivity(with: Date())
                workout.end()
            default:
                break
            }
        }
        workout = nil
    }

    nonisolated private static func authHandler(
        _ onResult: @escaping @MainActor @Sendable (Bool) -> Void
    ) -> @Sendable (Bool, (any Error)?) -> Void {
        { allowed, _ in
            Task { @MainActor in
                onResult(allowed)
            }
        }
    }

    nonisolated func workoutSession(
        _ workoutSession: HKWorkoutSession,
        didChangeTo toState: HKWorkoutSessionState,
        from fromState: HKWorkoutSessionState,
        date: Date
    ) {
        let token = ObjectIdentifier(workoutSession)
        let ended = toState == .ended || toState == .stopped
        Task { @MainActor in
            guard ended else { return }
            if let workout = self.workout, ObjectIdentifier(workout) == token {
                self.workout = nil
            }
            // Therapy `onExpired` already restarts a live walk. A workout we just
            // stopped (or that failed) must not immediately start another session.
        }
    }

    nonisolated func workoutSession(_ workoutSession: HKWorkoutSession, didFailWithError error: Error) {
        let token = ObjectIdentifier(workoutSession)
        Task { @MainActor in
            if let workout = self.workout, ObjectIdentifier(workout) == token {
                self.workout = nil
            }
        }
    }
}
