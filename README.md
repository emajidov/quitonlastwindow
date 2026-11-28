# LastWindowQuit

A tiny macOS menu bar app that gives you Windows/Linux behavior: **when you close an app's last window, the app quits.**

- Normal quit only (like ⌘Q) — apps still ask about unsaved changes and can cancel. Never force quits.
- Minimized windows count as open windows. Hidden apps (⌘H) are left alone.
- Only reacts when a window closes; apps that launch without a window keep running.
- Two modes: **All apps except excluded** (default) or **Only selected apps**.
- Default exclusions: Finder, Music, Mail, Messages, Calendar and KeyBridge. Menu-bar-only apps and
  `LSUIElement` utilities (such as KeyBridge showing its settings window) are always left running.
- Optional delay (0–10 s) before quitting; if the app opens a new window in that time, it keeps running.
- Settings are stored in `UserDefaults` (`io.github.lastwindowquit.LastWindowQuit`).

Requires macOS 13 or later.

## Build

Only the Command Line Tools are needed (no Xcode):

```sh
./build.sh          # release build → build/LastWindowQuit.app (ad-hoc signed)
./build.sh --test   # run the unit tests first
```

`build.sh` picks the newest installed SDK whose SwiftUI interface doesn't declare `macro State`
(Command Line Tools lack the SwiftUI macro plugin newer SDKs need), builds in release mode, assembles
the app bundle with `Resources/Info.plist`, and ad-hoc signs it. Intermediate build products go to
`~/Library/Caches/LastWindowQuit/build` (override with `SCRATCH_PATH`), because iCloud-synced folders
such as Desktop add Finder metadata that breaks code signing.

Tests use Swift Testing (Command Line Tools don't ship XCTest; `build.sh` passes the Testing macro
plugin path explicitly because incremental Command Line Tools builds can lose it) and cover `QuitPolicy`, the pure
"should this app quit?" decision in `Sources/LastWindowQuitCore`.

## Install and grant permission

1. Copy the app and strip Finder metadata picked up in iCloud-synced folders:
   ```sh
   ditto build/LastWindowQuit.app /Applications/LastWindowQuit.app
   xattr -cr /Applications/LastWindowQuit.app
   ```
2. Open it. A window-with-✕ icon appears in the menu bar and Settings opens.
3. Click **Grant Access…** and enable LastWindowQuit in
   **System Settings › Privacy & Security › Accessibility**. Monitoring starts automatically within a
   couple of seconds — no restart needed.

Because the app is ad-hoc signed, macOS treats every rebuild as a new app. After rebuilding, remove
LastWindowQuit from the Accessibility list (−) and add/enable it again.

## Usage

Menu bar menu:

- **Enabled** — turn the behavior on or off.
- **Exclude _App_** — toggle exclusion for the frontmost app.
- **Settings…** — open the settings window.
- **Quit LastWindowQuit**

Settings window:

- **Apps** — choose the mode and edit the list (excluded apps or selected apps). Add apps with
  **Add Running App** or **Choose App…**, remove them with **Remove**, or **Restore Defaults**.
- **General** — enable/disable, **Launch at login**, and the quit delay.

## How it works

`WindowMonitor` creates an `AXObserver` for every running regular app, listening for
`kAXWindowCreatedNotification` on the app and `kAXUIElementDestroyedNotification` on each window, and
counts `kAXWindowsAttribute` (which includes minimized windows). `NSWorkspace` launch/terminate/activate
notifications keep the set of observed apps up to date. When a window is destroyed and the count drops
from at least one to zero, `QuitPolicy` decides whether to quit; after a short grace period (or the
configured delay) the count is checked again and the app gets a normal `terminate()`.
