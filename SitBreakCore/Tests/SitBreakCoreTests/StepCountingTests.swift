import Foundation
import Testing
@testable import SitBreakCore

@MainActor
final class RecordingStepCounter: StepCounting {
    private(set) var origin: Date?
    private(set) var stopCount = 0
    private var continuation: AsyncStream<Int>.Continuation?

    func updates(from start: Date) -> AsyncStream<Int> {
        origin = start
        let stream = AsyncStream.makeStream(of: Int.self, bufferingPolicy: .bufferingNewest(1))
        continuation = stream.continuation
        return stream.stream
    }

    func cumulativeSteps(since start: Date) async -> Int {
        origin = start
        return 0
    }

    func stop() {
        stopCount += 1
        continuation?.finish()
        continuation = nil
    }

    func yield(_ steps: Int) {
        continuation?.yield(steps)
    }
}

@Suite
struct StepCountingTests {
    @Test @MainActor func protocolStreamYieldsAndStopFinishes() async {
        let counter = RecordingStepCounter()
        let origin = Date(timeIntervalSince1970: 1_700_000_000)
        var received: [Int] = []
        let consumer = Task { @MainActor in
            for await value in counter.updates(from: origin) {
                received.append(value)
            }
        }
        counter.yield(12)
        counter.stop()
        await consumer.value
        #expect(counter.origin == origin)
        #expect(counter.stopCount == 1)
        #expect(received == [12])
    }
}
