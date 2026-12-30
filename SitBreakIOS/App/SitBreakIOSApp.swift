import SwiftUI

/// iOS 17+ companion. Installing this target from Xcode also installs SitBreakWatch
/// on a paired Apple Watch (`com.madebyelliot.SitBreak.ios.watchkitapp`).
@main
struct SitBreakIOSApp: App {
    @State private var bridge = PhoneWatchBridge()

    var body: some Scene {
        WindowGroup {
            PhoneRoot(session: bridge.session)
                .tint(PhoneColor.ink)
                .preferredColorScheme(.light)
        }
    }
}
