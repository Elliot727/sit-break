import SwiftUI

struct IdleView: View {
    var session: BreakSessionModel
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                ConnectionStatus(
                    presence: MacPresence(
                        isConnected: session.isConnected,
                        connectionLabel: session.connectionLabel
                    )
                )
                Spacer()
                Button {
                    showSettings = true
                } label: {
                    Image(systemName: "gearshape")
                        .font(.body)
                        .foregroundStyle(SitBreakStyle.secondaryInk)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Settings")
            }

            Spacer(minLength: 0)

            VStack(spacing: 8) {
                Text(session.countdownText)
                    .font(.system(size: 76, weight: .regular).monospacedDigit())
                    .foregroundStyle(SitBreakStyle.ink)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)
                Text("\(session.settings.stepTarget) steps to unlock")
                    .font(.subheadline)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
            }

            Spacer(minLength: 0)

            PrimaryBreakButton(title: "Start Break") {
                session.startBreak()
            }
            .padding(.bottom, 8)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SitBreakStyle.canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showSettings) {
            PostureSettingsSheet(session: session)
        }
        .onAppear { session.onIdleAppear() }
        .onDisappear { session.onIdleDisappear() }
    }
}
