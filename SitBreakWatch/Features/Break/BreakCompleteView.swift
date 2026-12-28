import SitBreakCore
import SwiftUI

struct BreakCompleteView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: SitBreakSpace.sm) {
            Spacer(minLength: SitBreakSpace.none)
            Text("Mac unlocked")
                .font(.headline.weight(.semibold))
                .foregroundStyle(SitBreakStyle.unlocked)
                .multilineTextAlignment(.center)
            Spacer(minLength: SitBreakSpace.none)
            PrimaryBreakButton(title: "Done") {
                session.finishAndSleep()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
