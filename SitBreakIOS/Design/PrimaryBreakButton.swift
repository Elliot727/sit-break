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
                .padding(.vertical, SitBreakSpace.xl)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: SitBreakRadius.control))
        .tint(SitBreakStyle.cobalt)
    }
}
