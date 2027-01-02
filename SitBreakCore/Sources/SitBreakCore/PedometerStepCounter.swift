#if canImport(CoreMotion)
import CoreMotion
import Foundation
import os

/// Shared CMPedometer adapter. Handlers are built in `nonisolated` helpers so CoreMotion
/// can call them on its queue without a Swift 6 `swift_task_checkIsolated` trap.
@MainActor
public final class PedometerStepCounter: StepCounting {
    private let pedometer = CMPedometer()
    private var continuation: AsyncStream<Int>.Continuation?
    private var generation = 0

    public init() {}

    public func updates(from start: Date) -> AsyncStream<Int> {
        generation += 1
        let generation = generation
        pedometer.stopUpdates()
        continuation?.finish()
        continuation = nil
        let stream = AsyncStream.makeStream(of: Int.self, bufferingPolicy: .bufferingNewest(1))
        continuation = stream.continuation
        stream.continuation.onTermination = Self.terminationHandler(generation: generation) { [weak self] generation in
            Task { @MainActor in
                guard let self, self.generation == generation else { return }
                self.stop()
            }
        }
        guard CMPedometer.isStepCountingAvailable() else {
            return stream.stream
        }
        pedometer.startUpdates(from: start, withHandler: Self.liveUpdateHandler(continuation: stream.continuation))
        return stream.stream
    }

    public func cumulativeSteps(since start: Date) async -> Int {
        guard CMPedometer.isStepCountingAvailable() else { return 0 }
        return await withCheckedContinuation { continuation in
            pedometer.queryPedometerData(
                from: start,
                to: Date(),
                withHandler: Self.queryHandler(continuation: continuation)
            )
        }
    }

    public func stop() {
        generation += 1
        pedometer.stopUpdates()
        continuation?.finish()
        continuation = nil
    }

    nonisolated private static func liveUpdateHandler(
        continuation: AsyncStream<Int>.Continuation
    ) -> CMPedometerHandler {
        { data, _ in
            guard let steps = data?.numberOfSteps.intValue else { return }
            continuation.yield(steps)
        }
    }

    nonisolated private static func queryHandler(
        continuation: CheckedContinuation<Int, Never>
    ) -> CMPedometerHandler {
        let resumed = OSAllocatedUnfairLock(initialState: false)
        return { data, _ in
            let shouldResume = resumed.withLock { done in
                if done { return false }
                done = true
                return true
            }
            guard shouldResume else { return }
            continuation.resume(returning: data?.numberOfSteps.intValue ?? 0)
        }
    }

    nonisolated private static func terminationHandler(
        generation: Int,
        onStop: @escaping @Sendable (Int) -> Void
    ) -> @Sendable (AsyncStream<Int>.Continuation.Termination) -> Void {
        { _ in
            onStop(generation)
        }
    }
}
#endif
