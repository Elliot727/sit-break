import Foundation
import Observation
import SitBreakCore

@Observable
@MainActor
final class OverlayModel {
    var skipHoldProgress: Double = 0
    var settings: SitBreakSettings = .default
    var liveSteps: Int = 0
    var skipHoldDuration: TimeInterval = SitBreakTiming.default.skipHoldDuration
    var onSkipHoldChanged: ((Bool) -> Void)?
    var onSkipHoldCompleted: (() -> Void)?
}
