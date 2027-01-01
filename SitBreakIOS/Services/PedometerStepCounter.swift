import CoreMotion
import Foundation
import SitBreakCore

@MainActor
final class PedometerStepCounter: StepCounting {
    private let pedometer = CMPedometer()
    private var continuation: AsyncStream<Int>.Continuation?
    private var generation = 0

    func updates(from start: Date) -> AsyncStream<Int> {
        generation += 1
        let generation = generation
        pedometer.stopUpdates()
        continuation?.finish()
        continuation = nil
        return AsyncStream { [weak self] continuation in
            Task { @MainActor in
                guard let self, self.generation == generation else { return }
                self.continuation = continuation
                continuation.onTermination = { [weak self] _ in
                    Task { @MainActor in
                        guard let self, self.generation == generation else { return }
                        self.stop()
                    }
                }
                guard CMPedometer.isStepCountingAvailable() else { return }
                self.pedometer.startUpdates(from: start) { data, _ in
                    let steps = data?.numberOfSteps.intValue
                    guard let steps else { return }
                    continuation.yield(steps)
                }
            }
        }
    }

    func cumulativeSteps(since start: Date) async -> Int {
        guard CMPedometer.isStepCountingAvailable() else { return 0 }
        return await withCheckedContinuation { continuation in
            CMPedometer().queryPedometerData(from: start, to: Date()) { data, _ in
                continuation.resume(returning: data?.numberOfSteps.intValue ?? 0)
            }
        }
    }

    func stop() {
        generation += 1
        pedometer.stopUpdates()
        continuation?.finish()
        continuation = nil
    }
}
