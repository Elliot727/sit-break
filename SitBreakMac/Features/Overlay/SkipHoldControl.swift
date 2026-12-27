import SwiftUI

struct SkipHoldControl: View {
    let progress: Double
    let holdSeconds: TimeInterval
    var onHoldChanged: (Bool) -> Void
    var onHoldCompleted: () -> Void

    @State private var pressing = false
    @State private var localProgress: Double = 0
    @State private var holdTask: Task<Void, Never>?

    var body: some View {
        let shown = max(progress, localProgress)
        VStack(spacing: 8) {
            Text("Hold to skip")
                .font(.body)
                .foregroundStyle(Color(red: 58 / 255, green: 60 / 255, blue: 66 / 255))
            Capsule()
                .fill(Color(red: 110 / 255, green: 112 / 255, blue: 118 / 255))
                .overlay(alignment: .leading) {
                    GeometryReader { geo in
                        Capsule()
                            .fill(SitBreakStyle.ink)
                            .frame(width: max(0, geo.size.width * shown))
                    }
                }
                .frame(height: 8)
                .clipShape(Capsule())
            Text("\(Int((shown * holdSeconds).rounded()))s")
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color(red: 58 / 255, green: 60 / 255, blue: 66 / 255))
        }
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in
                    if !pressing {
                        pressing = true
                        localProgress = 0
                        onHoldChanged(true)
                        startLocalHold()
                    }
                }
                .onEnded { _ in
                    stopLocalHold()
                    pressing = false
                    localProgress = 0
                    onHoldChanged(false)
                }
        )
        .onLongPressGesture(minimumDuration: holdSeconds, maximumDistance: 80) {
            stopLocalHold()
            localProgress = 1
            onHoldCompleted()
        }
        .accessibilityLabel("Skip, on a call")
        .accessibilityHint("Hold for five seconds to skip this break")
    }

    private func startLocalHold() {
        stopLocalHold()
        let started = Date()
        let duration = max(0.1, holdSeconds)
        holdTask = Task { @MainActor in
            while !Task.isCancelled {
                let p = min(1, Date().timeIntervalSince(started) / duration)
                localProgress = p
                if p >= 1 {
                    onHoldCompleted()
                    return
                }
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    private func stopLocalHold() {
        holdTask?.cancel()
        holdTask = nil
    }
}
