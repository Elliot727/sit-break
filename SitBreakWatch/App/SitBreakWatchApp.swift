import SwiftUI
import WatchKit

/// watchOS 10+ companion embedded in SitBreakIOS.
@main
struct SitBreakWatchApp: App {
    /// watchOS still delivers background refresh tasks through a WatchKit delegate.
    @WKApplicationDelegateAdaptor(WatchAppDelegate.self) private var appDelegate
    @State private var bridge = PhoneWatchBridge()

    var body: some Scene {
        WindowGroup {
            WatchRoot(session: bridge.session)
                .tint(SitBreakStyle.cobalt)
                .foregroundStyle(SitBreakStyle.ink)
                .containerBackground(SitBreakStyle.canvas, for: .navigation)
        }
    }
}

private struct WatchRoot: View {
    var session: BreakSessionModel

    var body: some View {
        NavigationStack {
            Group {
                if session.phase == .idle {
                    IdleView(session: session)
                } else {
                    BreakView(session: session)
                }
            }
        }
    }
}
