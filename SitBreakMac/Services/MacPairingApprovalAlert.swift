import AppKit
import SitBreakCore

@MainActor
enum MacPairingApprovalAlert {
    static func run(
        deviceName: String,
        sas: ShortAuthString,
        deadline: Date,
        isCancelled: @escaping @Sendable () -> Bool
    ) -> Bool {
        let alert = NSAlert()
        alert.messageText = "\(deviceName) wants to pair with Sit Break"
        alert.informativeText = "Check that this number matches the phone."
        let field = NSTextField(labelWithString: sas.display)
        field.font = .monospacedDigitSystemFont(ofSize: 32, weight: .medium)
        field.alignment = .center
        field.isBezeled = false
        field.drawsBackground = false
        field.sizeToFit()
        alert.accessoryView = field
        alert.addButton(withTitle: "Allow")
        alert.addButton(withTitle: "Deny")
        let watchdog = PairingAlertWatchdog(deadline: deadline, isCancelled: isCancelled)
        let allowed = alert.runModal() == .alertFirstButtonReturn
        watchdog.invalidate()
        return allowed
    }
}

/// Fires in `.common` run-loop modes so a modal alert cannot sit past the pairing window.
private final class PairingAlertWatchdog: NSObject {
    private var timer: Timer?
    private let deadline: Date
    private let isCancelled: @Sendable () -> Bool

    init(deadline: Date, isCancelled: @escaping @Sendable () -> Bool) {
        self.deadline = deadline
        self.isCancelled = isCancelled
        super.init()
        let timer = Timer(timeInterval: 0.4, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    @objc private func tick() {
        if Date() >= deadline || isCancelled() {
            NSApp.stopModal(withCode: .alertSecondButtonReturn)
        }
    }

    func invalidate() {
        timer?.invalidate()
        timer = nil
    }
}
