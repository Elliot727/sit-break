import SwiftUI

/// First launch. Bluetooth, Motion, and Notifications only. The phone does not use the microphone.
struct OnboardingView: View {
    var session: BreakSessionModel
    var onFinish: () -> Void

    @State private var step = Step.concept
    @State private var blockMinutes: Int

    init(session: BreakSessionModel, onFinish: @escaping () -> Void) {
        self.session = session
        self.onFinish = onFinish
        let current = session.settings.sitDurationMinutes
        let nearest = BlockPicker.choices.min(by: { abs($0 - current) < abs($1 - current) }) ?? 30
        _blockMinutes = State(initialValue: nearest)
    }

    var body: some View {
        switch step {
        case .concept:
            ConceptStepView(session: session) {
                step = .sitLength
            }
        case .sitLength:
            SitLengthStepView(minutes: $blockMinutes) {
                session.settings.sitDurationMinutes = blockMinutes
                session.settings.save()
                step = .permissions
            }
        case .permissions:
            PermissionsStepView(session: session) {
                step = .handshake
            }
        case .handshake:
            HandshakeStepView(session: session, minutes: blockMinutes, onFinish: onFinish)
        }
    }

    private enum Step {
        case concept
        case sitLength
        case permissions
        case handshake
    }
}
 
