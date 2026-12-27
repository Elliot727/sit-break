import Foundation
import SitBreakCore
import WatchKit

/// Starts a self-care `WKExtendedRuntimeSession` only after the user begins a break.
@MainActor
final class ExtendedRuntimeController: NSObject, WKExtendedRuntimeSessionDelegate, ExtendedRuntimeRunning {
    private var session: WKExtendedRuntimeSession?
    var onExpired: (() -> Void)?

    var isRunning: Bool {
        session?.state == .running
    }

    @MainActor
    override init() {
        super.init()
    }

    func startFromUserAction() {
        invalidate()
        let session = WKExtendedRuntimeSession()
        session.delegate = self
        self.session = session
        session.start()
    }

    func invalidate() {
        session?.invalidate()
        session = nil
    }

    nonisolated func extendedRuntimeSessionDidStart(_ extendedRuntimeSession: WKExtendedRuntimeSession) {}

    nonisolated func extendedRuntimeSessionWillExpire(_ extendedRuntimeSession: WKExtendedRuntimeSession) {
        Task { @MainActor in
            self.onExpired?()
        }
    }

    nonisolated func extendedRuntimeSession(
        _ extendedRuntimeSession: WKExtendedRuntimeSession,
        didInvalidateWith reason: WKExtendedRuntimeSessionInvalidationReason,
        error: Error?
    ) {
        Task { @MainActor in
            self.session = nil
        }
    }
}
