import SitBreakCore
import SwiftUI

struct BreakCompleteView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: SitBreakSpace.sm) {
            Spacer(minLength: 0)
            Text("Mac unlocked")
                .font(.headline.weight(.semibold))
                .foregroundStyle(SitBreakStyle.unlocked)
                .multilineTextAlignment(.center)
            Spacer(minLength: 0)
            PrimaryBreakButton(title: "Done") {
                session.finishAndSleep()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
