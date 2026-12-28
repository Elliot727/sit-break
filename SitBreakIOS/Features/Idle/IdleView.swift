import SwiftUI

struct IdleView: View {
    var session: BreakSessionModel
    @State private var showSettings = false
    @State private var motion = MotionAccess()
    @State private var notifications = NotificationAccess()

    var body: some View {
        VStack(spacing: 0) {
            PhoneHeader(
                presence: MacPresence(
                    isConnected: session.isConnected,
                    connectionLabel: session.connectionLabel
                ),
                showsSettings: true
            ) {
                showSettings = true
            }

            Spacer(minLength: 0)

            VStack(spacing: 10) {
                if session.countdownText != "—" {
                    Text(session.countdownText)
                        .font(.system(size: 76, weight: .regular).monospacedDigit())
                        .foregroundStyle(SitBreakStyle.ink)
                        .minimumScaleFactor(0.5)
                        .lineLimit(1)
                }
                Text("\(session.settings.stepTarget) steps to unlock")
                    .font(.title3)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
                if motion.status == .denied || motion.status == .restricted {
                    Text("Motion is blocked. Steps will not count.")
                        .font(.subheadline)
                        .foregroundStyle(SitBreakStyle.secondaryInk)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                }
                if notifications.status == .denied {
                    Text("Notifications are off.")
                        .font(.subheadline)
                        .foregroundStyle(SitBreakStyle.secondaryInk)
                        .multilineTextAlignment(.center)
                        .padding(.top, 6)
                }
            }

            Spacer(minLength: 0)

            PrimaryBreakButton(title: "Start Break") {
                session.startBreak()
            }
            .disabled(!session.canStartBreak)
            .padding(.bottom, 8)
        }
        .padding(.horizontal, 24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SitBreakStyle.canvas.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .sheet(isPresented: $showSettings) {
            PostureSettingsSheet(session: session)
        }
        .onAppear {
            motion.refresh()
            notifications.refresh()
            session.onIdleAppear()
        }
        .onDisappear { session.onIdleDisappear() }
    }
}
