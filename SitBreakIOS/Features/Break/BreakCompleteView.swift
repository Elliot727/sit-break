import SitBreakCore
import SwiftUI

struct BreakCompleteView: View {
    var session: BreakSessionModel

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            Text("Mac unlocked")
                .font(.title.weight(.semibold))
                .foregroundStyle(SitBreakStyle.unlocked)
            Spacer(minLength: 0)
            PrimaryBreakButton(title: "Done") {
                session.finishAndSleep()
            }
            .padding(.bottom, SitBreakSpace.sm)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
