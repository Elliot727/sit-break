import Foundation

/// Refreshes the sit countdown caption once per second while the Mac is counting.
@MainActor
final class MacStatusLabelClock {
    private var task: Task<Void, Never>?
    private var generation = 0

    func stop() {
        generation += 1
        task?.cancel()
        task = nil
    }

    func ensure(
        countsDown: @escaping () -> Bool,
        label: @escaping () -> String?,
        setLabel: @escaping (String) -> Void
    ) {
        guard countsDown() else {
            stop()
            return
        }
        guard task == nil else { return }
        generation += 1
        let generation = self.generation
        task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                let fraction = Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 1)
                let delay = fraction == 0 ? 1 : (1 - fraction)
                try? await Task.sleep(for: .seconds(delay))
                guard let self, !Task.isCancelled, self.generation == generation else { return }
                guard countsDown() else { break }
                if let next = label() {
                    setLabel(next)
                }
            }
            guard let self, self.generation == generation else { return }
            self.task = nil
        }
    }
}
