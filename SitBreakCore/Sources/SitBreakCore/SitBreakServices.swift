import Foundation

/// HID / session idle measurement used by the Mac sit timer.
@MainActor
public protocol IdleMeasuring: AnyObject {
    func idleSeconds(now: Date) -> TimeInterval
}

/// Full-screen lock overlay while a break is active.
@MainActor
public protocol OverlayPresenting: AnyObject {
    var onSkipHoldChanged: ((Bool) -> Void)? { get set }
    var onSkipHoldCompleted: (() -> Void)? { get set }
    func sync(
        phase: SitBreakPhase,
        skipHoldProgress: Double,
        settings: SitBreakSettings,
        skipHoldDuration: TimeInterval,
        liveSteps: Int
    )
    /// After sleep, bring the lock overlay back if the break is still pending.
    func reassertPresentation()
}

/// Mac BLE peripheral: advertise SitBreak and accept UNLOCK / CONFIG / START writes.
@MainActor
public protocol BreakAdvertising: AnyObject {
    /// Return true when the Mac accepts the unlock.
    var onUnlock: ((SitBreakBLEProtocol.UnlockPayload) -> Bool)? { get set }
    var onConfig: ((SitBreakBLEProtocol.ConfigPayload) -> Void)? { get set }
    var onStart: (() -> Void)? { get set }
    var onEnd: (() -> Void)? { get set }
    var onSteps: ((Int) -> Void)? { get set }
    /// `nil` when the radio is on. Otherwise a short reason the Mac cannot advertise.
    var onRadioChange: ((String?) -> Void)? { get set }
    /// True while an iPhone or Watch is subscribed to status.
    var onPhoneLink: ((Bool) -> Void)? { get set }
    func sync(status: SitBreakBLEProtocol.StatusPayload)
    /// Latest unlock gate for the BLE radio. Used to answer ATT writes on the
    /// CoreBluetooth queue without sending `CBATTRequest` across isolation.
    func noteWritePolicy(_ policy: MacBLEWritePolicy)
    func beginPairing()
    func forgetPairedDevices()
    func pairingPresentation(now: Date) -> MacPairingPresentation
    /// Allow or deny the device currently showing a check number.
    func decidePendingPairing(allowed: Bool)
    /// Close the pairing window and reject a device that is waiting.
    func cancelPairingWindow()
    /// Restart advertising after system or display wake. GATT often looks up while dead.
    func recoverAfterWake()
}

/// Local break-started alerts (Mac menu bar app or iOS companion).
@MainActor
public protocol BreakNotifying: AnyObject {
    func requestPermission()
    func notifyBreakStarted(stepTarget: Int, breakID: Int)
    /// Arms or clears the alert for the moment the sit countdown hits zero.
    /// `nil` removes a pending alert. Passing a date replaces the pending one.
    func scheduleBreakDue(at date: Date?, stepTarget: Int, breakID: Int)
    func clear()
}

/// Phone ↔ Watch link so a Mac break can open the Watch break screen.
@MainActor
public protocol CompanionLinking: AnyObject {
    func activate()
    func pingStartBreak()
    func pingEndBreak()
    func pingCancelBreak()
    func pingSteps(_ count: Int)
    /// Tells the other device when the sit countdown hits zero. `nil` means not counting.
    func pingBreakDue(_ date: Date?, stepTarget: Int)
    func pingPairing(_ credential: PairedMacCredential?)
    /// Token stamped on the local “time to stand” banner.
    func ensureAlertBreakID() -> Int
    /// True when tapping that banner should start a walk.
    func shouldHonorNotification(breakID: Int, delivered: Date, macPhase: SitBreakPhase) -> Bool
}

/// iPhone / Watch BLE central talking to the Mac SitBreak service.
@MainActor
public protocol MacUnlockTransport: AnyObject {
    var connectionLabel: String { get }
    var macStatus: String? { get }
    /// True while the Mac is holding a break because another app is capturing the microphone.
    var microphoneInUse: Bool { get }
    var remoteStepTarget: Int? { get }
    var remoteAPTResetEnabled: Bool? { get }
    var remoteSitDuration: TimeInterval? { get }
    /// Nil until a status packet arrives. This is the menu switch, not the live hold.
    var remoteHoldForMicrophone: Bool? { get }
    /// Nil until a status packet arrives. Shared Live Activity switch.
    var remoteShowLiveActivity: Bool? { get }
    var isConnected: Bool { get }
    var didUnlock: Bool { get }
    var needsRetry: Bool { get }
    var remoteLiveSteps: Int { get }
    var remotePhase: SitBreakPhase { get }
    /// When the current sit hits its duration. Nil unless the Mac is counting down.
    var breakDueAt: Date? { get }
    var onBreakStarted: ((String) -> Void)? { get set }
    var onUnlocked: (() -> Void)? { get set }
    var onStateChanged: (() -> Void)? { get set }
    var onPaired: ((PairedMacCredential) -> Void)? { get set }
    var onPairingFailed: ((String) -> Void)? { get set }
    var onPairingCheck: ((String) -> Void)? { get set }
    var onCredentialInvalidated: (() -> Void)? { get set }
    func applyPairedCredential(_ credential: PairedMacCredential?)
    func beginAutoPairing()
    func cancelPairing()
    func keepAlive()
    func peekStatusWhileOpen()
    func prepareForBreak()
    func sendUnlock(steps: Int, aptResetCompleted: Bool)
    func sendConfig(
        stepTarget: Int,
        aptResetEnabled: Bool,
        sitDurationMinutes: Int?,
        holdForMicrophone: Bool?,
        showLiveActivity: Bool?
    )
    func sendStartBreak()
    func sendEndBreak()
    func sendSteps(_ count: Int)
    func sleep()
}

/// Live step counts for the walking phase.
@MainActor
public protocol StepCounting: AnyObject {
    func updates(from start: Date) -> AsyncStream<Int>
    /// Steps taken from `start` through now. This includes steps missed while live updates were stalled.
    func cumulativeSteps(since start: Date) async -> Int
    func stop()
}

/// watchOS physical-therapy runtime so a walk keeps counting with the wrist down.
@MainActor
public protocol ExtendedRuntimeRunning: AnyObject {
    var onExpired: (() -> Void)? { get set }
    var isRunning: Bool { get }
    func startFromUserAction()
    func invalidate()
}

extension OverlayPresenting {
    public func reassertPresentation() {}
}

extension BreakAdvertising {
    public func noteWritePolicy(_ policy: MacBLEWritePolicy) {}
    public func beginPairing() {}
    public func forgetPairedDevices() {}
    public func pairingPresentation(now: Date) -> MacPairingPresentation { MacPairingPresentation() }
    public func decidePendingPairing(allowed: Bool) {}
    public func cancelPairingWindow() {}
    public func recoverAfterWake() {}
}

extension CompanionLinking {
    public func pingPairing(_ credential: PairedMacCredential?) {}
}

extension MacUnlockTransport {
    public func applyPairedCredential(_ credential: PairedMacCredential?) {}
    public func beginAutoPairing() {}
    public func cancelPairing() {}
}

/// Companion walking / APT / unlock flow.
public enum CompanionBreakPhase: Equatable, Sendable {
    case idle
    case walking
    case aptReset
    case sending
    case complete
}
