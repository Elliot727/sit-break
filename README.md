# Take a Lap

The Mac, iPhone, and Watch apps are named Take a Lap. This repository stays `sit-break`.

Native Swift menu bar app for macOS, with an iPhone app and an Apple Watch companion. You sit, the Mac locks, and you walk to unlock it. No backend and no extra hardware.

Defaults are a 30-minute sit, 150 steps, and a 30-second posture reset. The menu bar can change the sit (15–60 minutes, step 5) and the step target (50–500, step 10), and can turn the posture reset off.

The Watch app is embedded in SitBreakIOS. Running SitBreakIOS from Xcode onto a paired iPhone also installs SitBreakWatch. The phone and the Watch each talk to the Mac over CoreBluetooth. The phone and Watch talk to each other over WatchConnectivity.

## Open in Xcode

```bash
git clone https://github.com/Elliot727/sit-break.git
cd sit-break
open SitBreak.xcodeproj
```

This is a normal Xcode project. Open it in Xcode 16 or later. The apps and SitBreakCore use Swift 6. Each app folder is a synchronized group, so a new Swift file in `SitBreakMac`, `SitBreakIOS`, `SitBreakWatch`, or `SitBreakLiveActivity` is part of that target. Do not generate the project.

Signing: **SitBreakMac**, **SitBreakIOS**, **SitBreakWatch**, and **SitBreakLiveActivity** → Signing & Capabilities → your team. Change the `com.madebyelliot` prefix to your own on every bundle ID, and keep the Watch companion ID equal to the iPhone bundle ID.

| Target | Bundle ID |
| --- | --- |
| SitBreakMac | `com.madebyelliot.SitBreak` |
| SitBreakIOS | `com.madebyelliot.SitBreak.ios` |
| SitBreakWatch | `com.madebyelliot.SitBreak.ios.watchkitapp` |
| SitBreakLiveActivity | `com.madebyelliot.SitBreak.ios.liveactivity` |

Watch `WKCompanionAppBundleIdentifier` is `com.madebyelliot.SitBreak.ios`.

### Run Mac

Scheme **SitBreakMac**, destination **My Mac**, Run. Grant Bluetooth. It is a menu bar app (`LSUIElement`, no Dock icon).

App Sandbox is off (`com.apple.security.app-sandbox` = false). Idle monitoring and the all-Spaces lock screen cannot run sandboxed. `com.apple.security.device.bluetooth` stays on for CoreBluetooth advertising.

The Mac advertises the SitBreak service while the menu bar app is running and Bluetooth is on.

### Run iPhone (installs Watch)

1. Pair Apple Watch with the iPhone.
2. Scheme **SitBreakIOS**, destination your iPhone.
3. Run. Xcode installs Take a Lap on the phone and on the paired Watch.
4. On first launch the iPhone shows the step target, asks how long a focus block is, then asks for Bluetooth, Motion, and Notifications. It does not ask for the microphone. The last step says to open Take a Lap on the Mac. After that, sitting is a countdown ring, and Settings is under Start Break. The Watch asks for Motion and Bluetooth the first time that app opens.

To debug the Watch alone: scheme **SitBreakWatch**, destination the paired Watch or a watchOS simulator.

Package tests:

```bash
cd SitBreakCore && swift test
```

## What the apps do

The Mac counts sitting time once a sit has started, including stretches when you are not touching the keyboard. In the last 5 minutes it waits for a short pause, then locks. If you never pause, it still locks within 3 minutes after the countdown hits zero. If another app is capturing the microphone when that break is about to start, the countdown holds and the menu says “Microphone in use”. Take a Lap checks again every few seconds until the mic is free. Dictation and Siri do not hold it. The check does not record audio and does not ask for microphone permission. The Mac menu and the iPhone settings sheet both include sit length, step target, posture reset, and “Hold if the mic is in use”. Turn that off and a break starts on schedule even while an app has the microphone. When it is on, the phone says “Microphone in use” and keeps that same countdown. Those flags share the existing status byte. Break identity is two extra bytes on status and unlock, so status stays 19 bytes. On the air, a command write adds a 4-byte counter and an 8-byte HMAC, so an unlock is 18 bytes and still fits the default 20-byte ATT payload. A phone settings change adds one byte to the config payload. The Watch still sends the shorter config.

Hold **Skip** on the Mac lock screen for 5 seconds to end the break and record a skip. The iPhone and the Watch cannot end a break. **Skip** on the posture screen only finishes that stretch and unlocks. It does not record a skip.

Start a break from the menu bar, the iPhone, or the Watch. On watchOS 11, Double Tap is the primary action: from the idle screen it starts the walk, and on the posture screen it starts the 30-second clock. It does not skip, retry, or dismiss. On watchOS 10 that posture clock starts as soon as the screen appears. Only one device counts steps per break. If a paired Watch with Take a Lap is reachable, the Watch owns the walk: it runs the pedometer, talks to the Mac, and does the posture reset. The iPhone mirrors that progress (WatchConnectivity step pings and/or the Mac’s live step count) and goes to Done when the owner unlocks. If there is no reachable Watch, the iPhone owns the walk. The phone takes over only if the Watch stays unreachable for about 10 seconds with no Watch progress while the Mac is still locked; a Watch that appears later mirrors for that break and does not steal it. Out of Bluetooth range, both stay on the step screen, show that the Mac is disconnected, and keep the owner’s count. The latest total is sent when the link returns.

The iPhone keeps the countdown, the walk, and the posture timer on the Lock Screen and in the Dynamic Island. That Live Activity uses the same light background and dark type as the phone, with a bar instead of the ring. The Mac and the Watch do not show one.

The iPhone and the Watch schedule a “Time to stand” alert from the sit countdown. It still appears if Take a Lap is not on screen. The phone saves that time once it has seen the sit, then iOS delivers the alert after you leave the app. Allow Notifications when the iPhone asks. The phone also sends that time to the Watch. A dropped Bluetooth link does not cancel an alert that is already set.

The first time the Mac app opens, a rounded paper window in the center of the screen is pairing. It says to open Take a Lap on the iPhone or Apple Watch and keep it nearby. The Watch app installs with the iPhone app. An unpaired phone or Watch starts the handshake on its own. Both sides show the same six-digit number. Allow on the Mac only if that number matches. The long-term key is sent after Allow. Deny rejects that device. Not now closes the window and stops pairing. The window also closes once a paired phone or Watch is connected. The sit timer still runs. Pair a device in the menu opens that window again for two minutes, and it stays open after the first Allow so the phone and the Watch can both join. Forget paired devices rotates the Mac key, so the phone and Watch must pair again. If the iPhone is already paired and the Watch app is installed, the phone sends the key to the Watch. The Watch can also pair on its own if it has no key. The menu says “iPhone linked” only while a device that received the key is connected, and “Open Take a Lap on your iPhone” until then. If Bluetooth is off or blocked, it says so and the iPhone is not linked. Start Break on the iPhone and Watch stays disabled while Bluetooth is off or blocked. A walk that has already started keeps counting.

## Layout

Spacing is a 4pt scale in `SitBreakSpace`: 4, 8, 12, 16, 24, and 32. Type is a 4pt scale in `SitBreakType`. Radii are 8 and 12. Shared sRGB colors live in `SitBreakColor`. The Mac turns those into SwiftUI in `SitBreakFont` and `SitBreakStyle`. The iPhone uses `PhoneColor`. The Watch uses black and white `WatchColor`. Sit length, step target, and the skip hold stay in `SitBreakSettings`.

```
SitBreakCore/                 Swift package (no UI frameworks)
SitBreakMac/                  macOS 14+ menu bar (App, Design, Features, Models, Services, Resources)
SitBreakIOS/                  iOS 17+ (embeds Watch; App, Design, Features, Models, Services, Resources)
SitBreakWatch/                watchOS 10+ companion, same folder split as iOS
SitBreakLiveActivity/         iOS Lock Screen and Dynamic Island extension
SitBreak.xcodeproj            native Xcode project (folder-synchronized targets)
scripts/generate-app-icons.py cobalt ring on the paper app icon
```

## SitBreakCore

| Type | Role |
| --- | --- |
| `SitBreakEngine` | Pause-aware sit state machine. Inject `SitBreakClock` / `ManualClock`. |
| `AwayTracker` | Sleep, lock, and session-switch events in; sit-timer action out. 10-minute reset. |
| `SitBreakPhase` | `idle`, `sitting`, `approachingLock`, `activeBreak`, `skipped` |
| `SitBreakSettings` | Defaults: sit 30m, 150 steps, posture reset on for 30s |
| `DailyTallyStore` | Mac `recordHit()` and `recordSkip()` |
| `SitBreakBLEProtocol` | Locked UUIDs and the binary packet codec. Protocol version 3 |
| `PairingSession` | Two-minute commit-then-reveal window, one Allow at a time, five failures max |
| `AuthenticatedWrite` | Command payload, a counter, and an 8-byte HMAC |
| `BreakAlertPlanner` | When the phone or Watch should schedule, fire, or clear the stand alert |
| `SitSessionStore` | Mac sit intervals. Local only. No heatmap screen yet |
| `SitHeatmap` | 7×24 average sitting minutes from those sessions |
| `WatchPrimaryAction` | watchOS 11 Double Tap: start the walk or the posture clock, never skip |
| `SitBreakMetrics` | 4pt spacing and type, two radii, and the sRGB colors |

## BLE

Use `CBUUID(nsuuid: SitBreakBLEProtocol.serviceUUID)`. Protocol version is 3. The Mac notifies status. The phone and Watch write commands. Every packet starts with a kind byte. Multi-byte numbers are little-endian. Default ATT MTU is 23, minus 3 bytes of opcode and handle, so a characteristic value is at most 20 bytes unless the link negotiates more. Status is 19 bytes: phase, flags (paused, posture reset, microphone in use, hold for mic, hide Live Activity), remaining snapshot, step target, live steps, sit duration, `startedAt` as unix seconds (`0` means none), and a 16-bit `breakID` so an unlock names the lock it belongs to. Unlock is 6 bytes (steps, posture flag, 16-bit `breakID`). A 17-byte status or 4-byte unlock is malformed. Phase bytes stay 0 idle, 1 sitting, 2 approaching, 4 break, and 5 skipped. Byte 3 is an old break packet and still decodes as a break. Companions tick the countdown from `startedAt` and do not move that anchor.

Command writes on the air are that payload, then a 4-byte counter, then an 8-byte HMAC-SHA256. The Mac rejects a write that does not verify. Status is not signed and never carries the secret. Identity is a 20-byte read: version, a pairing-mode flag, the Mac ID, and the secret epoch. A companion that cannot read version 3 shows “Update Sit Break on all devices”. Challenge is a 16-byte nonce. Pairing is commit-then-reveal on its own characteristic. The phone or Watch commits, the Mac reveals, the phone reveals, and both compute the same six-digit check. The Mac wraps the 16-byte secret with X25519 and AES-GCM only after Allow. The commit, offer, reveal, and sealed records are larger than 20 bytes and use the negotiated MTU. The pairing characteristic is readable and writable without a system Bluetooth bond, because a menu-bar Mac does not present that sheet. The check number and Allow are the gate.

| Kind | Byte | Bytes | Who writes it |
| --- | --- | --- | --- |
| status | 1 | 19 | Mac notifies |
| start | 2 | 1 | Phone or Watch |
| unlock | 3 | 6 | Phone or Watch |
| config | 4 | 4, or 5 from the phone | Phone or Watch |
| end | 5 | 1 | Codec only. Companions do not end a break |
| steps | 6 | 3 | Phone or Watch |

| | UUID |
| --- | --- |
| Service | `A15B1701-5B17-4AE0-9A4E-53495442524B` |
| Command (write) | `A15B1702-5B17-4AE0-9A4E-53495442524B` |
| Status (read + notify) | `A15B1703-5B17-4AE0-9A4E-53495442524B` |
| Identity (read) | `A15B1704-5B17-4AE0-9A4E-53495442524B` |
| Challenge (read) | `A15B1705-5B17-4AE0-9A4E-53495442524B` |
| Pairing (read + write) | `A15B1706-5B17-4AE0-9A4E-53495442524B` |

The advert is the service UUID only. A local name plus this 128-bit UUID does not fit in a 31-byte advert.

## Privacy strings

- **Mac, iOS, Watch:** `NSBluetoothAlwaysUsageDescription`
- **iOS and Watch:** `NSMotionUsageDescription` (pedometer)
- **iOS:** `UIBackgroundModes` = `bluetooth-central`. Restore id `sitbreak.ios.central`
- **Watch:** `WKBackgroundModes` = `physical-therapy`. `WKRunsIndependentlyOfCompanionApp`. The extended runtime session keeps counting for up to an hour with the wrist down. The Watch does not restore Bluetooth state
- **Mac:** `LSUIElement`. `NSBluetoothPeripheralUsageDescription`. App Sandbox off. No microphone privacy string. Call detection reads Core Audio process state and does not record

## License

[MIT](LICENSE). Copyright (c) 2026 Elliot Silver.
