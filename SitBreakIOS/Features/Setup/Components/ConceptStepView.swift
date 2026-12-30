import SwiftUI

struct ConceptStepView: View {
    var session: BreakSessionModel
    var onNext: () -> Void

    var body: some View {
        OnboardingPage(
            title: "Sit, then walk\nit off",
            unit: "steps ends your break",
            hint: "Your break finishes when you’ve walked, not when you tap it away.",
            buttonTitle: "Next",
            hero: {
                HeroNumber(text: "\(session.settings.stepTarget)")
                    .font(.system(size: 150, weight: .bold))
            },
            middle: {
                OnboardingPill(text: "\(session.settings.sitDurationMinutes) min sitting  →  \(session.settings.stepTarget) steps")
            },
            action: onNext
        )
    }
}
