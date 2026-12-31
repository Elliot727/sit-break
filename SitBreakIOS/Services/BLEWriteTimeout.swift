import Foundation
import SitBreakCore

/// Arms the Core write-response deadline. Firing still belongs to `MacUnlockClient`.
@MainActor
final class BLEWriteTimeout {
    private var task: Task<Void, Never>?

    func start(onFire: @escaping @MainActor () -> Void) {
        task?.cancel()
        task = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(SitBreakBLEWriteQueue.writeResponseTimeout))
            guard let self, !Task.isCancelled else { return }
            self.task = nil
            onFire()
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }
}
