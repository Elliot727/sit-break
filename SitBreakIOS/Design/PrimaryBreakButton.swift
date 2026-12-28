import SitBreakCore
import SwiftUI

struct PrimaryBreakButton: View {
    var title: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .padding(.vertical, SitBreakSpace.lg)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: SitBreakRadius.md))
        .tint(SitBreakStyle.cobalt)
    }
}
