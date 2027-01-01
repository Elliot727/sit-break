# SitBreakMac

Menu bar app, lock overlay, idle monitor, and BLE peripheral. Sources live here. The Xcode target is in the repo-root `SitBreak.xcodeproj` and links SitBreakCore.

## Run in Xcode

1. Open `SitBreak.xcodeproj` (repository root) in Xcode 16 or later. The app and SitBreakCore use Swift 6.
2. Scheme **SitBreakMac**, destination **My Mac**.
3. Run. Take a Lap appears in the menu bar (no Dock icon). The countdown is an `NSStatusItem` title. Grant Bluetooth when prompted.

Open the repo-root `SitBreak.xcodeproj` directly. Link `SitBreakCore`; do not copy it into this target.
