import Foundation

enum PhoneClock {
    static func seconds(from clock: String) -> Int? {
        let parts = clock.split(separator: ":")
        guard parts.count == 2, let minutes = Int(parts[0]), let seconds = Int(parts[1]) else { return nil }
        return minutes * 60 + seconds
    }

    static func breakAt(remaining seconds: Int) -> String {
        let date = Date().addingTimeInterval(TimeInterval(seconds))
        let time = date.formatted(date: .omitted, time: .shortened)
        return "Break at \(time)"
    }
}
