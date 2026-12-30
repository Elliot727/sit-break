import SitBreakCore
import SwiftUI

struct SettingsGrabber: View {
    var body: some View {
        Capsule()
            .fill(PhoneColor.grabber)
            .frame(width: 36, height: 5)
            .padding(.top, SitBreakSpace.sm)
    }
}
