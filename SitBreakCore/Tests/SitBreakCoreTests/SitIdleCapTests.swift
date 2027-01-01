import Foundation
import Testing
@testable import SitBreakCore

@Suite
struct SitIdleCapTests {
    @Test func resumeWallCapsHIDIdle() {
        let wall = Date(timeIntervalSince1970: 1_000)
        #expect(SitIdleCap.capped(hidIdle: 40, resumeWall: nil, wall: wall) == 40)
        let resume = wall.addingTimeInterval(-2)
        #expect(SitIdleCap.capped(hidIdle: 40, resumeWall: resume, wall: wall) == 2)
        #expect(SitIdleCap.capped(hidIdle: 1, resumeWall: resume, wall: wall) == 1)
    }
}
