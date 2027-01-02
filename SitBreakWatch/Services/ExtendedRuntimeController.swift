import Foundation
import SitBreakCore
import WatchKit

/// Physical-therapy session. `start()` needs a user action; `start(at:)` can be
/// scheduled from a BLE / WatchConnectivity walk so the wrist-down clock still runs.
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
        launch(immediate: true)
    }

    func startInBackground() {
        launch(immediate: false)
    }

    func invalidate() {
        session?.invalidate()
        session = nil
    }

    private func launch(immediate: Bool) {
        invalidate()
        let session = WKExtendedRuntimeSession()
        session.delegate = self
        self.session = session
        if immediate {
            session.start()
        } else {
            session.start(at: Date().addingTimeInterval(1))
        }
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
            self.onExpired?()
        }
    }
}
