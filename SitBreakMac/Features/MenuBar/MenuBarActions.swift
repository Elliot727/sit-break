import SitBreakCore
import SwiftUI

struct MenuBarActions: View {
    var model: AppModel

    var body: some View {
        VStack(spacing: SitBreakSpace.xs) {
            Button("Start Break") {
                model.startBreakNow()
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.roundedRectangle(radius: SitBreakRadius.sm))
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
