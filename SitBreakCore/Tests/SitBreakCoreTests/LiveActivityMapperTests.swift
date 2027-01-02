import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct LiveActivityMapperTests {
    private let now = Date(timeIntervalSince1970: 1_700_000_000)

    @Test func idleWithoutAMacSnapshotKeepsARestoredActivity() {
        let snapshot = LiveActivitySnapshot(phase: .idle, macLinkKnown: false)
        #expect(LiveActivityMapper.command(from: snapshot, now: now) == .keep)
    }

    @Test func idleWithAKnownMacAndNoClockEndsTheActivity() {
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            macStatus: "Idle",
            countdownText: "—",
            macLinkKnown: true
        )
        #expect(LiveActivityMapper.command(from: snapshot, now: now) == .end)
    }

    @Test func sittingUsesTheDueRangeWhenTheClockIsRunning() throws {
        let end = now.addingTimeInterval(20 * 60)
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            breakDueAt: end,
            sitDuration: 30 * 60,
            macLinkKnown: true
        )
        let content = try requireShow(snapshot, "expected sitting content")
        #expect(content.title == "Sitting")
        #expect(content.symbol == "timer")
        #expect(content.countsDown)
        #expect(content.rangeEnd == end)
        #expect(content.rangeStart == end.addingTimeInterval(-30 * 60))
        #expect(content.caption.hasPrefix("Break at "))
    }

    @Test func pausedSitUsesTheClockTextAndDoesNotTick() throws {
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            macStatus: "Paused 12:00",
            sitMinutes: 30,
            countdownText: "12:00",
            macLinkKnown: true
        )
        let content = try requireShow(snapshot, "expected paused sitting content")
        #expect(content.title == "Sitting")
        #expect(content.value == "12:00")
        #expect(content.caption == "Paused")
        #expect(!content.countsDown)
        #expect(abs(content.progress - 0.4) < 0.0001)
    }

    @Test func microphoneHoldUsesOnHoldCopy() throws {
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            microphoneInUse: true,
            macStatus: "Microphone in use 5:00",
            sitMinutes: 30,
            countdownText: "5:00",
            macLinkKnown: true
        )
        let content = try requireShow(snapshot, "expected hold content")
        #expect(content.title == "On hold")
        #expect(content.symbol == "mic.fill")
        #expect(content.caption == "Paused")
    }

    @Test func sitClockTextWithoutADueTimeStillShows() throws {
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            sitMinutes: 30,
            countdownText: "29:37",
            macLinkKnown: true
        )
        let content = try requireShow(snapshot, "expected sitting clock")
        #expect(content.title == "Sitting")
        #expect(content.value == "29:37")
        #expect(!content.countsDown)
        #expect(content.caption.hasPrefix("Break at "))
    }

    @Test func walkingProgress() throws {
        let snapshot = LiveActivitySnapshot(
            phase: .walking,
            steps: 75,
            stepTarget: 150,
            macLinkKnown: true
        )
        let content = try requireShow(snapshot, "expected walking content")
        #expect(content.title == "Walking")
        #expect(content.value == "75")
        #expect(content.caption == "of 150 steps")
        #expect(abs(content.progress - 0.5) < 0.0001)
        #expect(content.symbol == "figure.walk")
        #expect(!content.countsDown)
        #expect(content.handoff == nil)
    }

    @Test func walkingWatchOwnerMapsHandoffCopy() throws {
        let snapshot = LiveActivitySnapshot(
            phase: .walking,
            steps: 40,
            stepTarget: 150,
            macLinkKnown: true,
            walkOwner: .watch
        )
        let content = try requireShow(snapshot, "expected walking with Watch owner")
        #expect(content.handoff == WalkHandoffPresentation.phoneBreak(.watch))
        #expect(content.handoff?.label == "Counting on Watch")
        #expect(content.handoff?.symbol == "applewatch")
    }

    @Test func walkingPhoneOwnerOmitsHandoffCopy() throws {
        let snapshot = LiveActivitySnapshot(
            phase: .walking,
            steps: 40,
            stepTarget: 150,
            macLinkKnown: true,
            walkOwner: .phone
        )
        let content = try requireShow(snapshot, "expected walking with phone owner")
        #expect(content.handoff == nil)
    }

    @Test func liveActivityContentDecodesWithoutHandoff() throws {
        let json = """
        {"title":"Walking","value":"75","caption":"of 150 steps","progress":0.5,"countsDown":false,"symbol":"figure.walk"}
        """.data(using: .utf8)!
        let content = try JSONDecoder().decode(LiveActivityContent.self, from: json)
        #expect(content.title == "Walking")
        #expect(content.handoff == nil)
    }

    @Test func liveActivityContentRoundTripsHandoff() throws {
        let original = LiveActivityContent(
            title: "Walking",
            value: "40",
            caption: "of 150 steps",
            progress: 40.0 / 150.0,
            symbol: "figure.walk",
            handoff: WalkHandoffPresentation.phoneBreak(.watch)
        )
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(LiveActivityContent.self, from: data)
        #expect(decoded.handoff == original.handoff)
        #expect(decoded.handoff?.label == "Counting on Watch")
    }

    @Test func postureCountdownRange() throws {
        let end = now.addingTimeInterval(12)
        let snapshot = LiveActivitySnapshot(
            phase: .aptReset,
            aptSecondsRemaining: 12,
            aptDuration: 30,
            aptDeadline: end,
            macLinkKnown: true
        )
        let content = try requireShow(snapshot, "expected posture content")
        #expect(content.title == "Posture reset")
        #expect(content.value == "12")
        #expect(content.caption == "seconds")
        #expect(content.rangeStart == end.addingTimeInterval(-30))
        #expect(content.rangeEnd == end)
        #expect(content.countsDown)
        #expect(abs(content.progress - (12.0 / 30.0)) < 0.0001)
        #expect(content.symbol == "figure.stand")
    }

    @Test func unlockingAndDone() throws {
        let sending = LiveActivitySnapshot(phase: .sending, steps: 150, macLinkKnown: true)
        let unlock = try requireShow(sending, "expected unlocking content")
        #expect(unlock.title == "Unlocking")
        #expect(unlock.progress == 1)
        #expect(unlock.symbol == "lock.open")
        #expect(unlock.handoff == nil)

        let done = LiveActivitySnapshot(
            phase: .complete,
            steps: 150,
            macLinkKnown: true,
            walkOwner: .watch
        )
        let complete = try requireShow(done, "expected done content")
        #expect(complete.title == "Done")
        #expect(complete.caption == "steps walked")
        #expect(complete.symbol == "checkmark")
        #expect(complete.handoff == nil)
    }

    @Test func nonWalkingPhasesIgnoreWalkOwner() throws {
        let sending = LiveActivitySnapshot(
            phase: .sending,
            steps: 150,
            macLinkKnown: true,
            walkOwner: .watch
        )
        let unlock = try requireShow(sending, "expected unlocking without handoff")
        #expect(unlock.handoff == nil)

        let posture = LiveActivitySnapshot(
            phase: .aptReset,
            aptSecondsRemaining: 12,
            aptDuration: 30,
            aptDeadline: now.addingTimeInterval(12),
            macLinkKnown: true,
            walkOwner: .watch
        )
        let postureContent = try requireShow(posture, "expected posture without handoff")
        #expect(postureContent.handoff == nil)
    }

    @Test func walkingWithZeroTargetHasNoProgress() throws {
        let snapshot = LiveActivitySnapshot(
            phase: .walking,
            steps: 10,
            stepTarget: 0,
            macLinkKnown: true
        )
        let content = try requireShow(snapshot, "expected walking with zero target")
        #expect(content.progress == 0)
        #expect(content.caption == "of 0 steps")
    }

    @Test func clockParseRejectsAnEmDash() {
        #expect(LiveActivityMapper.seconds(fromClock: "—") == nil)
        #expect(LiveActivityMapper.seconds(fromClock: "29:37") == 29 * 60 + 37)
    }

    @Test func offEndsEvenWhileWalking() {
        let snapshot = LiveActivitySnapshot(
            phase: .walking,
            steps: 40,
            stepTarget: 150,
            macLinkKnown: true,
            showLiveActivity: false,
            walkOwner: .watch
        )
        #expect(LiveActivityMapper.command(from: snapshot, now: now) == .end)
    }

    @Test func offEndsInsteadOfKeepingARestoredActivity() {
        let snapshot = LiveActivitySnapshot(
            phase: .idle,
            macLinkKnown: false,
            showLiveActivity: false
        )
        #expect(LiveActivityMapper.command(from: snapshot, now: now) == .end)
    }

    @Test func onAgainShowsWalking() throws {
        let snapshot = LiveActivitySnapshot(
            phase: .walking,
            steps: 40,
            stepTarget: 150,
            macLinkKnown: true,
            showLiveActivity: true
        )
        let content = try requireShow(snapshot, "expected walking after turning Live Activity on")
        #expect(content.title == "Walking")
        #expect(content.value == "40")
    }

    private func requireShow(_ snapshot: LiveActivitySnapshot, _ message: Comment) throws -> LiveActivityContent {
        let command = LiveActivityMapper.command(from: snapshot, now: now)
        guard case .show(let content) = command else {
            Issue.record(message)
            return try #require(Optional<LiveActivityContent>.none)
        }
        return content
    }
}
