import SwiftUI

/// iOS 17+ companion. Installing this target from Xcode also installs SitBreakWatch
/// on a paired Apple Watch (`com.madebyelliot.SitBreak.ios.watchkitapp`).
@main
struct SitBreakIOSApp: App {
    @State private var bridge = PhoneWatchBridge()

    var body: some Scene {
        WindowGroup {
            PhoneRoot(session: bridge.session)
                .tint(SitBreakStyle.cobalt)
                .preferredColorScheme(.light)
        }
    }
}

private struct PhoneRoot: View {
    var session: BreakSessionModel
    @AppStorage("sitbreak.ios.setup.v2") private var setupDone = false

    var body: some View {
        NavigationStack {
            Group {
                if !setupDone, session.phase == .idle {
                    SetupView(session: session) {
                        setupDone = true
                    }
                } else if session.phase == .idle {
                    IdleView(session: session)
                } else {
                    BreakView(session: session)
                }
            }
        }
    }
}
