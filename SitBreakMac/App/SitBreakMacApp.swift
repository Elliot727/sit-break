import AppKit
import SitBreakCore
import SwiftUI

/// MenuBarExtra's label does not redraw on a one-second timer. An NSStatusItem
/// button title does, so the countdown is applied there on every change.
@main
@MainActor
enum SitBreakMacMain {
    static func main() {
        let delegate = AppDelegate()
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = delegate
        withExtendedLifetime(delegate) {
            app.run()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var menuBar: MenuBarController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        let menuBar = MenuBarController()
        self.menuBar = menuBar
        menuBar.start()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        menuBar?.prepareForTermination()
    }
}

@MainActor
final class MenuBarController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let popover = NSPopover()
    private var model: AppModel?
    private var introPanel: CompanionIntroPanel?
    private var renderedTitle = ""
    private var renderedSymbol = ""

    func start() {
        let model = AppModel()
        self.model = model
        model.onInterfaceChange = { [weak self] in
            self?.render()
        }
        model.onOpenPairing = { [weak self] in
            self?.presentPairingWindow()
        }

        if let button = statusItem.button {
            button.target = self
            button.action = #selector(togglePopover)
            button.imagePosition = .imageLeading
            button.font = NSFont.monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .regular)
        }

        let host = NSHostingController(rootView: MenuBarView().environment(model))
        host.sizingOptions = [.preferredContentSize]
        popover.contentViewController = host
        popover.behavior = .transient
        render()
        // The status item window is not on screen until this turn ends.
        Task { @MainActor in
            self.presentIntroIfNeeded()
        }
    }

    private func presentIntroIfNeeded() {
        guard let model, model.showsCompanionIntro else { return }
        presentPairingWindow()
    }

    private func presentPairingWindow() {
        guard let model else { return }
        if let introPanel {
            introPanel.makeKeyAndOrderFront(nil)
            return
        }
        let panel = CompanionIntroPanel(model: model) { [weak self] in
            self?.closeIntro()
        }
        panel.centerOnScreen()
        introPanel = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func closeIntro() {
        introPanel?.orderOut(nil)
        introPanel = nil
    }

    func render() {
        guard let model, let button = statusItem.button else { return }
        if renderedSymbol != model.menuSymbol {
            renderedSymbol = model.menuSymbol
            let image = NSImage(systemSymbolName: model.menuSymbol, accessibilityDescription: model.statusText)
            image?.isTemplate = true
            button.image = image
        }
        if renderedTitle != model.menuBarTitle {
            renderedTitle = model.menuBarTitle
            button.title = " " + model.menuBarTitle
        }
        button.toolTip = "\(model.statusText) \(model.formattedCountdown)"
    }

    @objc private func togglePopover() {
        guard let button = statusItem.button else { return }
        if popover.isShown {
            popover.performClose(nil)
            return
        }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
    }

    func prepareForTermination() {
        model?.prepareForTermination()
    }
}
