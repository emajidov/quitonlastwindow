# Contributing to QuitOnLastWindow

Thanks for helping! Bug reports, ideas and pull requests are welcome.

## Reporting bugs and requesting features
- Search [existing issues](https://github.com/emajidov/quitonlastwindow/issues) first.
- For bugs, include your macOS version, the QuitOnLastWindow version, the app that misbehaved, and your mode and quit delay.

## Development
Requires macOS 13+ and Xcode or the Command Line Tools.

```bash
./build.sh --test        # runs unit tests, then builds build/QuitOnLastWindow.app, .dmg and .zip
open build/QuitOnLastWindow.app
```

Project layout:
- `Sources/QuitOnLastWindowCore/QuitPolicy.swift` — the pure "should this app quit?" decision and default exclusions
- `Sources/QuitOnLastWindow/WindowMonitor.swift` — Accessibility observers that count windows and quit apps
- `Sources/QuitOnLastWindow/AppSettings.swift` — settings persistence and launch at login
- `Sources/QuitOnLastWindow/AppDelegate.swift`, `SettingsView.swift` — menu bar and SwiftUI settings UI
- `scripts/make-icon.swift` — draws the app icon; run `swift scripts/make-icon.swift` to regenerate `Resources/AppIcon.icns`, `docs/icon.png` and `docs/og-image.png`
- `docs/` — the project website (GitHub Pages)

## Pull requests
1. Fork the repo and create a branch from `main`.
2. Keep changes focused. Add or update tests in `Tests/QuitOnLastWindowCoreTests` when you change `QuitPolicy`.
3. Make sure `swift build` and `swift test` pass (or `./build.sh --test` with only the Command Line Tools).
4. Add a line to the "Unreleased" section of [CHANGELOG.md](CHANGELOG.md).

## Releasing
1. In [CHANGELOG.md](CHANGELOG.md), rename "Unreleased" to the new version (e.g. `## [1.1.0]`) and add a new empty "Unreleased" section.
2. Commit, then tag and push: `git tag v1.1.0 && git push origin main v1.1.0`.

The release workflow sets the app version from the tag, builds `QuitOnLastWindow.dmg` and `QuitOnLastWindow.zip` and uses that version's CHANGELOG section as the release notes. It fails if the section is missing.

The Homebrew cask in [emajidov/homebrew-tap](https://github.com/emajidov/homebrew-tap) picks up the new release automatically within 6 hours. To update it right away, run its "Update QuitOnLastWindow cask" workflow.

By submitting a contribution, you agree that it is licensed under the [Apache License 2.0](LICENSE).
