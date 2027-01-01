import CoreAudio
import Darwin
import Foundation

/// Whether another app is capturing from a microphone.
///
/// Reads Core Audio process properties only. This does not open an input stream,
/// so it does not record and it does not need microphone permission.
@MainActor
protocol MicrophoneInputChecking: AnyObject {
    func inputIsRunning() -> Bool
}

@MainActor
final class MicrophoneMonitor: MicrophoneInputChecking {
    /// How often to re-read while a break is held. Property listeners on
    /// `kAudioProcessPropertyIsRunningInput` do not fire on macOS 26.
    static let pollInterval: TimeInterval = 3

    /// Speech daemons keep an input stream open without being a call.
    /// `corespeechd` does this for the whole time Listen for Siri is on.
    private static let ignoredBundleIDs: Set<String> = [
        "com.apple.CoreSpeech",
        "com.apple.assistantd",
        "com.apple.inputmethod.ironwood",
    ]

    private static let ignoredProcessNames: Set<String> = [
        "corespeechd",
        "assistantd",
        "DictationIM",
        "SiriNCService",
        "VoiceTriggerHelper",
    ]

    func inputIsRunning() -> Bool {
        let ownPID = ProcessInfo.processInfo.processIdentifier
        for process in Self.processIDs() {
            guard Self.uint32(kAudioProcessPropertyIsRunningInput, process) == 1 else { continue }
            guard let pid = Self.pid(process), pid != ownPID else { continue }
            if let bundleID = Self.bundleID(process), Self.ignoredBundleIDs.contains(bundleID) {
                continue
            }
            if let name = Self.processName(pid), Self.ignoredProcessNames.contains(name) {
                continue
            }
            return true
        }
        return false
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    /// Empty when the list cannot be read. A Core Audio error must not freeze the timer.
    private static func processIDs() -> [AudioObjectID] {
        var listAddress = address(kAudioHardwarePropertyProcessObjectList)
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &listAddress, 0, nil, &size) == noErr, size > 0 else {
            return []
        }
        let count = Int(size) / MemoryLayout<AudioObjectID>.size
        guard count > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(system, &listAddress, 0, nil, &size, &ids) == noErr else {
            return []
        }
        let written = Int(size) / MemoryLayout<AudioObjectID>.size
        if written < ids.count {
            ids.removeLast(ids.count - written)
        }
        return ids
    }

    private static func uint32(_ selector: AudioObjectPropertySelector, _ object: AudioObjectID) -> UInt32? {
        var property = address(selector)
        var value: UInt32 = 0
        var size = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(object, &property, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private static func pid(_ object: AudioObjectID) -> pid_t? {
        var property = address(kAudioProcessPropertyPID)
        var pid: pid_t = 0
        var size = UInt32(MemoryLayout<pid_t>.size)
        guard AudioObjectGetPropertyData(object, &property, 0, nil, &size, &pid) == noErr else { return nil }
        return pid
    }

    /// The HAL returns a +1 `CFString`. The caller releases it.
    private static func bundleID(_ object: AudioObjectID) -> String? {
        var property = address(kAudioProcessPropertyBundleID)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(object, &property, 0, nil, &size) == noErr,
              size == MemoryLayout<UnsafeRawPointer>.size else {
            return nil
        }
        var raw: UnsafeRawPointer?
        let status = withUnsafeMutablePointer(to: &raw) { pointer in
            AudioObjectGetPropertyData(object, &property, 0, nil, &size, pointer)
        }
        guard status == noErr, let raw else { return nil }
        return Unmanaged<CFString>.fromOpaque(raw).takeRetainedValue() as String
    }

    private static func processName(_ pid: pid_t) -> String? {
        var bytes = [CChar](repeating: 0, count: 256)
        guard proc_name(pid, &bytes, UInt32(bytes.count)) > 0 else { return nil }
        let utf8 = bytes.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
        guard !utf8.isEmpty else { return nil }
        return String(decoding: utf8, as: UTF8.self)
    }
}
