import Foundation
import SitBreakCore

extension BreakSessionModel {
    func applyRemoteDue(_ date: Date?, stepTarget: Int) {
        performAlert(alertPlan.receiveDue(date, stepTarget: stepTarget))
    }

    func applyRemoteBreakStarted(stepTarget: Int) {
        performAlert(alertPlan.breakStarted(stepTarget: stepTarget))
    }

    func syncBreakAlert() {
        guard isConnected else { return }
        // The break status has no due time. Clearing it here drops the scheduled
        // banner before breakStarted can see it, and a second banner is posted.
        switch ble.remotePhase {
        case .activeBreak:
            return
        default:
            performAlert(alertPlan.receiveDue(ble.breakDueAt, stepTarget: settings.stepTarget))
        }
    }

    func performAlert(_ command: BreakAlertCommand) {
        switch command {
        case .none:
            return
        case .cancelScheduled:
            notifier.scheduleBreakDue(at: nil, stepTarget: settings.stepTarget, breakID: 0)
            companion?.pingBreakDue(nil, stepTarget: settings.stepTarget)
        case .schedule(let date, let steps):
            let breakID = companion?.ensureAlertBreakID() ?? 0
            notifier.scheduleBreakDue(at: date, stepTarget: steps, breakID: breakID)
            companion?.pingBreakDue(date, stepTarget: steps)
        case .deliverNow(let steps):
            let breakID = companion?.ensureAlertBreakID() ?? 0
            notifier.scheduleBreakDue(at: nil, stepTarget: steps, breakID: breakID)
            notifier.notifyBreakStarted(stepTarget: steps, breakID: breakID)
            companion?.pingBreakDue(Date(), stepTarget: steps)
        }
    }
}
