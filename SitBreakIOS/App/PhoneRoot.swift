import SwiftUI

struct PhoneRoot: View {
    var session: BreakSessionModel
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("sitbreak.ios.intro.v1") private var introSeen = false
    @AppStorage("sitbreak.ios.setup.v2") private var setupDone = false

    var body: some View {
        NavigationStack {
            Group {
                if session.phase != .idle {
                    BreakView(session: session)
                } else if !introSeen || !setupDone {
                    OnboardingView(session: session) {
                        introSeen = true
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
