# Changelog

All notable changes to this project are documented here. This project follows [Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.0.0]
### Added
- First public release. Closing an app's last window quits the app (a normal quit, like ⌘Q), with two modes (all apps except excluded, or only selected apps), a default exclusion list, an optional quit delay and launch at login.
- Universal (Apple silicon + Intel) app, shipped as a drag-to-install `QuitOnLastWindow.dmg` and as `QuitOnLastWindow.zip`.
- Install with Homebrew: `brew install --cask emajidov/tap/quitonlastwindow`.
