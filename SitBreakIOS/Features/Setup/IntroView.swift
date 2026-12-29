import SitBreakCore
import SwiftUI

/// One screen before permissions. Names the Mac, this iPhone, and the Watch app.
struct IntroView: View {
    var onContinue: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.xxl) {
            VStack(alignment: .leading, spacing: SitBreakSpace.lg) {
                Text("Walk to unlock your Mac")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(SitBreakStyle.ink)
                Text("The Mac app locks the screen. This iPhone counts the steps.")
                    .font(.body)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
                Text("The Watch app comes with this install. Open the Watch app on your iPhone and install Sit Break there.")
                    .font(.body)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 0)

            PrimaryBreakButton(title: "Continue") {
                onContinue()
            }
        }
        .padding(.horizontal, SitBreakSpace.xl)
        .padding(.top, SitBreakSpace.xxl)
        .padding(.bottom, SitBreakSpace.lg)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(SitBreakStyle.canvas.ignoresSafeArea())
    }
}
