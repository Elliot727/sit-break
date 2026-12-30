import SwiftUI

struct AddStepsButton: View {
    var session: BreakSessionModel

    var body: some View {
#if targetEnvironment(simulator)
        Button("Add 10 steps") {
            session.debugAddSteps()
        }
        .font(.system(size: 13, weight: .medium))
        .foregroundStyle(PhoneColor.secondary)
        .padding(.top, 8)
#else
        EmptyView()
#endif
    }
}
