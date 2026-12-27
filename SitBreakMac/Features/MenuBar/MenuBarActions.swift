import SwiftUI

struct MenuBarActions: View {
    var model: AppModel

    var body: some View {
        VStack(spacing: 2) {
            Button("Start Break") {
                model.startBreakNow()
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: 8))
            .disabled(model.isBreakActive)
            .keyboardShortcut("b")

            Button(model.isPaused ? "Resume" : "Pause") {
                model.togglePause()
            }
            .buttonStyle(.borderless)
            .foregroundStyle(SitBreakStyle.secondaryInk)
            .disabled(model.isBreakActive)
            .keyboardShortcut("p")
        }
        .controlSize(.large)
        .frame(maxWidth: .infinity)
    }
}
