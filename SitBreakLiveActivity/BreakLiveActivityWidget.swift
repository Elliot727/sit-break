import SitBreakCore
import SwiftUI
import WidgetKit

@main
struct BreakLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: BreakActivityAttributes.self) { context in
            LapActivityView(state: context.state)
                .activityBackgroundTint(LapColor.canvas)
                .activitySystemActionForegroundColor(LapColor.ink)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.bottom) {
                    LapActivityView(state: context.state)
                }
            } compactLeading: {
                Image(systemName: context.state.symbol)
                    .foregroundStyle(.white)
            } compactTrailing: {
                compactValue(context.state)
            } minimal: {
                Image(systemName: context.state.symbol)
                    .foregroundStyle(.white)
            }
        }
    }

    @ViewBuilder
    private func compactValue(_ state: BreakActivityAttributes.ContentState) -> some View {
        Group {
            if let start = state.rangeStart, let end = state.rangeEnd, state.countsDown, end > start {
                Text(timerInterval: start...end, countsDown: true)
            } else {
                Text(state.value)
            }
        }
        .font(.system(size: SitBreakType.caption, weight: .semibold))
        .foregroundStyle(.white)
        .lineLimit(1)
        .minimumScaleFactor(SitBreakLayout.minScale)
    }
}
