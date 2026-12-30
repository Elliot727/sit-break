import SitBreakCore
import SwiftUI

struct UnlockingSpinner: View {
    var body: some View {
        ProgressView()
            .controlSize(.large)
            .tint(PhoneColor.ink)
            .padding(.top, SitBreakSpace.md)
    }
}
