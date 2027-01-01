import CoreGraphics
import Testing
@testable import SitBreakCore

@Suite
struct SitBreakMetricsTests {
    @Test func spacingScaleIsFourPoint() {
        #expect(SitBreakSpace.hairline == 1)
        #expect(SitBreakSpace.xs == 4)
        #expect(SitBreakSpace.sm == 8)
        #expect(SitBreakSpace.md == 12)
        #expect(SitBreakLayout.ringStart == -90)
        #expect(SitBreakLayout.dimmed == 0.2)
    }

    @Test func rgbaConvertsFromEightBitChannels() {
        let ink = SitBreakColor.ink
        #expect(abs(ink.red - 20.0 / 255) < 0.0001)
        #expect(abs(ink.green - 21.0 / 255) < 0.0001)
        #expect(abs(ink.blue - 24.0 / 255) < 0.0001)
        #expect(ink.alpha == 1)
        let faded = SitBreakRGBA(10, 20, 30, alpha: 0.5)
        #expect(faded.alpha == 0.5)
    }
}
