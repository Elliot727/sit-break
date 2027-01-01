import SwiftUI

/// watchOS 11 Double Tap. Always attached so a lone Skip / Done / Unlock button is not the implicit target.
struct WatchHandGesturePrimary: ViewModifier {
    var enabled: Bool

    func body(content: Content) -> some View {
        if #available(watchOS 11.0, *) {
            content.handGestureShortcut(.primaryAction, isEnabled: enabled)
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
