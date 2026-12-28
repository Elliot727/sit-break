import SitBreakCore
import SwiftUI

struct BreakCompleteView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: SitBreakSpace.none) {
            Spacer(minLength: SitBreakSpace.none)
            Text("Mac unlocked")
                .font(.title.weight(.semibold))
                .foregroundStyle(SitBreakStyle.unlocked)
            Spacer(minLength: SitBreakSpace.none)
            PrimaryBreakButton(title: "Done") {
                session.finishAndSleep()
            }
            .padding(.bottom, SitBreakSpace.sm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
