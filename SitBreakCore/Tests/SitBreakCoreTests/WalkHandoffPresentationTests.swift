import Testing
@testable import SitBreakCore

@Suite
struct WalkHandoffPresentationTests {
    @Test func watchOwnerShowsCountingOnWatch() {
        let hint = WalkHandoffPresentation.phoneBreak(.watch)
        #expect(hint?.label == "Counting on Watch")
        #expect(hint?.symbol == "applewatch")
    }

    @Test func phoneOwnerShowsNothing() {
        #expect(WalkHandoffPresentation.phoneBreak(.phone) == nil)
    }
}
