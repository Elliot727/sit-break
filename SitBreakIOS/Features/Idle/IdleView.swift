import SitBreakCore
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

            VStack(spacing: SitBreakSpace.md) {
                if session.countdownText != "—" {
                    Text(session.countdownText)
                        .font(SitBreakFont.phoneHero)
                        .foregroundStyle(SitBreakStyle.ink)
                        .minimumScaleFactor(SitBreakLayout.minScale)
                        .lineLimit(1)
                }
                Text(session.microphoneInUse ? "Microphone in use" : "\(session.settings.stepTarget) steps to unlock")
                    .font(.title3)
                    .foregroundStyle(SitBreakStyle.secondaryInk)
                if motion.status == .denied || motion.status == .restricted {
                    Text("Motion is blocked. Steps will not count.")
                        .font(.subheadline)
                        .foregroundStyle(SitBreakStyle.secondaryInk)
                        .multilineTextAlignment(.center)
                        .padding(.top, SitBreakSpace.sm)
                }
                if notifications.status == .denied {
                    Text("Notifications are off.")
                        .font(.subheadline)
                        .foregroundStyle(SitBreakStyle.secondaryInk)
                        .multilineTextAlignment(.center)
                        .padding(.top, SitBreakSpace.sm)
                }
            }

            Spacer(minLength: 0)

            PrimaryBreakButton(title: "Start Break") {
                session.startBreak()
            }
            .disabled(!session.canStartBreak)
            .padding(.bottom, SitBreakSpace.sm)
        }
        .padding(.horizontal, SitBreakSpace.xl)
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
