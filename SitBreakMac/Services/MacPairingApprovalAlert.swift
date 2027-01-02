import AppKit
import SitBreakCore

@MainActor
enum MacPairingApprovalAlert {
    static func run(deviceName: String, sas: ShortAuthString) -> Bool {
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
        return alert.runModal() == .alertFirstButtonReturn
    }
}
