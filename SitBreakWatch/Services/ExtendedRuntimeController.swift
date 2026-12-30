import Foundation
import SitBreakCore
import WatchKit

/// Physical-therapy session. It keeps running for up to an hour with the wrist down.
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
        let invalidated = ObjectIdentifier(extendedRuntimeSession)
        Task { @MainActor in
            // A late callback from the session we just replaced must not drop the new one.
            guard let session = self.session, ObjectIdentifier(session) == invalidated else { return }
            self.session = nil
        }
    }
}
