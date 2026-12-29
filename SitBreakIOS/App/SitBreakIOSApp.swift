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
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("sitbreak.ios.intro.v1") private var introSeen = false
    @AppStorage("sitbreak.ios.setup.v2") private var setupDone = false

    var body: some View {
        NavigationStack {
            Group {
                if session.phase != .idle {
                    BreakView(session: session)
                } else if !introSeen {
                    IntroView {
                        introSeen = true
                    }
                } else if !setupDone {
                    SetupView(session: session) {
                        setupDone = true
                    }
                } else {
                    IdleView(session: session)
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active {
                session.foregrounded()
            }
        }
    }
}
