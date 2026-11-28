<p align="center"><img src="docs/icon.png" alt="QuitOnLastWindow icon" width="128" height="128"></p>

# QuitOnLastWindow — quit Mac apps when you close their last window

[![CI](https://github.com/emajidov/quitonlastwindow/actions/workflows/ci.yml/badge.svg)](https://github.com/emajidov/quitonlastwindow/actions/workflows/ci.yml)
[![Latest release](https://img.shields.io/github/v/release/emajidov/quitonlastwindow)](https://github.com/emajidov/quitonlastwindow/releases/latest)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache_2.0-blue.svg)](LICENSE)
![macOS 13+](https://img.shields.io/badge/macOS-13%2B-black?logo=apple)
[![Homebrew](https://img.shields.io/badge/Homebrew-emajidov%2Ftap%2Fquitonlastwindow-FBB040?logo=homebrew)](https://github.com/emajidov/homebrew-tap)

**QuitOnLastWindow** is a free, open-source macOS menu bar app that gives you Windows/Linux behavior:
**when you close an app's last window, the app quits.** No more apps lingering in the Dock after you click the red ✕.

🌐 **Website:** https://emajidov.github.io/quitonlastwindow/ · ⬇️ **[Download the latest release](https://github.com/emajidov/quitonlastwindow/releases/latest)** · 🍺 **Homebrew:**

```bash
brew install --cask emajidov/tap/quitonlastwindow
```

## Features
- **Safe, normal quit** (like ⌘Q). Apps still ask about unsaved changes and can cancel. It never force quits.
- Minimized windows count as open windows. Hidden apps (⌘H) are left alone.
- Only reacts when a window closes; apps that launch without a window keep running.
- Two modes: **All apps except excluded** (default) or **Only selected apps**.
- Default exclusions: Finder, Music, Mail, Messages, Calendar and [KeyBridge](https://github.com/emajidov/keybridge). Menu-bar-only apps and
  `LSUIElement` utilities (such as KeyBridge showing its settings window) are always left running.
- Exclude the frontmost app with one click from the menu bar.
- Optional delay (0–10 s) before quitting; if the app opens a new window in that time, it keeps running.
- Launch at login.
- **Private.** Works offline, collects nothing, and never connects to the internet. Small and native (Swift/SwiftUI, no dependencies).

## Install
### Option 1: Homebrew (recommended)
```bash
brew install --cask emajidov/tap/quitonlastwindow
```
- Update: `brew upgrade --cask quitonlastwindow`
- Uninstall: `brew uninstall --cask quitonlastwindow` (add `--zap` to also remove settings)

The Homebrew install clears macOS's "downloaded from the internet" flag, so you won't see Apple's malware warning. You only need step 3 below (Accessibility).

### Option 2: Download
1. Download **`QuitOnLastWindow.dmg`** from the [latest release](https://github.com/emajidov/quitonlastwindow/releases/latest), open it and drag **QuitOnLastWindow** into the **Applications** folder. (A `QuitOnLastWindow.zip` is also available.)
2. The first time you open it, macOS shows *"Apple could not verify “QuitOnLastWindow” is free of malware…"*. This is expected; see [Troubleshooting](#apple-could-not-verify-quitonlastwindow-is-free-of-malware).
3. Open it. A window-with-✕ icon appears in the menu bar and Settings opens. Click **Grant Access…** and enable QuitOnLastWindow in
   **System Settings → Privacy & Security → Accessibility**. Monitoring starts within a couple of seconds — no restart needed.

## Usage

Menu bar menu:

- **Enabled** — turn the behavior on or off.
- **Exclude _App_** — toggle exclusion for the frontmost app.
- **Settings…** — open the settings window.
- **Quit QuitOnLastWindow**

Settings window:

- **Apps** — choose the mode and edit the list (excluded apps or selected apps). Add apps with
  **Add Running App** or **Choose App…**, remove them with **Remove**, or **Restore Defaults**.
- **General** — enable/disable, **Launch at login**, and the quit delay.

Settings are stored in `UserDefaults` (`io.github.quitonlastwindow.QuitOnLastWindow`).

## Build from source
Requires macOS 13+. Only the Command Line Tools are needed (no Xcode).

```bash
git clone https://github.com/emajidov/quitonlastwindow.git
cd quitonlastwindow
./build.sh          # → build/QuitOnLastWindow.app, .dmg and .zip (universal, ad-hoc signed)
./build.sh --test   # run the unit tests first
open build/QuitOnLastWindow.app
```

`build.sh` picks the newest installed SDK whose SwiftUI interface doesn't declare `macro State`
(Command Line Tools lack the SwiftUI macro plugin newer SDKs need), builds arm64 and x86_64 release binaries,
assembles a universal app bundle with `Resources/Info.plist` and the icon, ad-hoc signs it, and packages
`QuitOnLastWindow.dmg` and `QuitOnLastWindow.zip`. Intermediate build products go to
`~/Library/Caches/QuitOnLastWindow/build` (override with `SCRATCH_PATH`), because iCloud-synced folders
such as Desktop add Finder metadata that breaks code signing.

Tests use Swift Testing (Command Line Tools don't ship XCTest; `build.sh` passes the Testing macro
plugin path explicitly because incremental Command Line Tools builds can lose it) and cover `QuitPolicy`, the pure
"should this app quit?" decision in `Sources/QuitOnLastWindowCore`.

Pushing a `v*` tag makes GitHub Actions build the app and publish a GitHub release (see [CONTRIBUTING.md](CONTRIBUTING.md#releasing)).

Because the app is ad-hoc signed, macOS treats every rebuild as a new app. After rebuilding, remove
QuitOnLastWindow from the Accessibility list (−) and add/enable it again. If you copy a local build to
`/Applications`, run `xattr -cr /Applications/QuitOnLastWindow.app` to strip Finder metadata picked up in iCloud-synced folders.

## How it works

`WindowMonitor` creates an `AXObserver` for every running regular app, listening for
`kAXWindowCreatedNotification` on the app and `kAXUIElementDestroyedNotification` on each window, and
counts `kAXWindowsAttribute` (which includes minimized windows). `NSWorkspace` launch/terminate/activate
notifications keep the set of observed apps up to date. When a window is destroyed and the count drops
from at least one to zero, `QuitPolicy` decides whether to quit; after a short grace period (or the
configured delay) the count is checked again and the app gets a normal `terminate()`.

## Troubleshooting

### "Apple could not verify “QuitOnLastWindow” is free of malware"
**Why:** QuitOnLastWindow is free and open source, so it isn't signed with a paid Apple Developer ID or notarized by Apple. macOS blocks any downloaded app that Apple hasn't notarized. You can read and build all of the source code in this repository.

**Fix (pick one):**
- **Install with Homebrew:** `brew install --cask emajidov/tap/quitonlastwindow`. The cask clears the quarantine flag, so the warning doesn't appear.
- **Open Anyway:** click **Done** on the warning, open **System Settings → Privacy & Security**, scroll down to the message about QuitOnLastWindow and click **Open Anyway**, then confirm. On macOS 14 and earlier you can also right-click the app and choose **Open**.
- **Terminal:** remove the quarantine flag, then open the app again:
  ```bash
  xattr -dr com.apple.quarantine /Applications/QuitOnLastWindow.app
  ```

You only need to do this once per install.

### Apps don't quit after installing or updating
- Make sure QuitOnLastWindow is on in **System Settings → Privacy & Security → Accessibility**, and **Enabled** is checked in its menu.
- If it's listed more than once, or it's on but nothing happens, remove every QuitOnLastWindow entry with **–**, then open the app again and grant access once more. You can also reset the permission in Terminal: `tccutil reset Accessibility io.github.quitonlastwindow.QuitOnLastWindow`.
- Keep only one copy of the app (for example, the one in `/Applications`). Each copy gets its own Accessibility entry.
- Check that the app isn't excluded (or, in **Only selected apps** mode, that it's selected).

## FAQ
**Will I lose unsaved work?** No. QuitOnLastWindow sends a normal quit request, the same as ⌘Q. Apps ask you to save, and you can cancel.

**Can I keep some apps running?** Yes. Exclude them in Settings → Apps, or use **Exclude _App_** from the menu bar. Or switch to **Only selected apps** to opt in app by app.

**Why does an app sometimes stay open?** Apps that launch without a window, hidden apps (⌘H), menu-bar-only utilities and excluded apps are left alone. Minimized windows count as open windows.

## Contributing
Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) before you start. If QuitOnLastWindow helps you, please ⭐ the repo so other people can find it.

## License
[Apache License 2.0](LICENSE) © 2026 Elgun Majidov
