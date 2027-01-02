import SitBreakCore
import SwiftUI
import WidgetKit

/// Same grays as the iPhone screens. The bar replaces the ring.
enum LapColor {
    static let canvas = Color(red: 245 / 255, green: 245 / 255, blue: 245 / 255)
    static let ink = Color(red: 17 / 255, green: 17 / 255, blue: 20 / 255)
    static let secondary = Color(red: 107 / 255, green: 107 / 255, blue: 112 / 255)
    static let track = Color(red: 228 / 255, green: 228 / 255, blue: 230 / 255)
}

struct LapActivityView: View {
    var state: BreakActivityAttributes.ContentState

    var body: some View {
        VStack(alignment: .leading, spacing: SitBreakSpace.sm) {
            Text(state.title)
                .font(.system(size: SitBreakType.caption, weight: .semibold))
                .foregroundStyle(LapColor.secondary)
            valueText
                .font(.system(size: SitBreakType.large, weight: .bold))
                .foregroundStyle(LapColor.ink)
                .lineLimit(1)
                .minimumScaleFactor(SitBreakLayout.minScale)
            Text(state.caption)
                .font(.system(size: SitBreakType.caption, weight: .medium))
                .foregroundStyle(LapColor.secondary)
                .lineLimit(1)
            if let handoff = state.handoff {
                Label(handoff.label, systemImage: handoff.symbol)
                    .font(.system(size: SitBreakType.caption, weight: .medium))
                    .foregroundStyle(LapColor.secondary)
                    .labelStyle(.titleAndIcon)
                    .lineLimit(1)
            }
            bar
        }
        .padding(SitBreakSpace.lg)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LapColor.canvas)
    }

    @ViewBuilder
    private var valueText: some View {
        if let start = state.rangeStart, let end = state.rangeEnd, state.countsDown, end > start {
            Text(timerInterval: start...end, countsDown: true)
        } else {
            Text(state.value)
        }
    }

    @ViewBuilder
    private var bar: some View {
        if let start = state.rangeStart, let end = state.rangeEnd, state.countsDown, end > start {
            ProgressView(timerInterval: start...end, countsDown: true) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(LapBarStyle())
            .labelsHidden()
        } else {
            ProgressView(value: min(1, max(0, state.progress)), total: 1)
                .progressViewStyle(LapBarStyle())
                .labelsHidden()
        }
    }
}

struct LapBarStyle: ProgressViewStyle {
    func makeBody(configuration: Configuration) -> some View {
        let fraction = min(1, max(0, configuration.fractionCompleted ?? 0))
        GeometryReader { proxy in
            let width = proxy.size.width.isFinite ? max(0, proxy.size.width) : 0
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LapColor.track)
                Capsule()
                    .fill(LapColor.ink)
                    .frame(width: width * fraction)
            }
        }
        .frame(height: SitBreakSpace.sm)
    }
}
