import SitBreakCore
import SwiftUI

struct IdleView: View {
    var session: BreakSessionModel
    @State private var showSettings = false
    @State private var motion = MotionAccess()
    @State private var notifications = NotificationAccess()

    var body: some View {
        VStack(spacing: SitBreakSpace.none) {
            PhoneHeader(
                presence: MacPresence(
                    isConnected: session.isConnected,
                    connectionLabel: session.connectionLabel
                ),
                showsSettings: true
            ) {
                showSettings = true
            }

            Spacer(minLength: SitBreakSpace.none)

            VStack(spacing: SitBreakSpace.m) {
                if session.countdownText != "—" {
                    Text(session.countdownText)
                        .font(SitBreakFont.phoneHero)
                        .foregroundStyle(SitBreakStyle.ink)
                        .minimumScaleFactor(SitBreakLayout.minScaleHero)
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
                        .padding(.top, SitBreakSpace.s)
                }
                if notifications.status == .denied {
                    Text("Notifications are off.")
                        .font(.subheadline)
                        .foregroundStyle(SitBreakStyle.secondaryInk)
                        .multilineTextAlignment(.center)
                        .padding(.top, SitBreakSpace.s)
                }
            }

            Spacer(minLength: SitBreakSpace.none)

            PrimaryBreakButton(title: "Start Break") {
                session.startBreak()
            }
            .disabled(!session.canStartBreak)
            .padding(.bottom, SitBreakSpace.sm)
        }
        .padding(.horizontal, SitBreakSpace.screen)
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
