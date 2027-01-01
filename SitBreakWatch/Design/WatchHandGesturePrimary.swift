import SwiftUI

/// watchOS 11 Double Tap. watchOS 10 is a no-op. At most one control per screen should pass `true`.
struct WatchHandGesturePrimary: ViewModifier {
    var enabled: Bool

    func body(content: Content) -> some View {
        if enabled {
            if #available(watchOS 11.0, *) {
                content.handGestureShortcut(.primaryAction)
            } else {
                content
            }
        } else {
            content
        }
    }
}

extension View {
    func watchHandGesturePrimary(_ enabled: Bool) -> some View {
        modifier(WatchHandGesturePrimary(enabled: enabled))
    }
}
