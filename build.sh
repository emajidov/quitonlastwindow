#!/bin/bash
# Builds build/LastWindowQuit.app (release, ad-hoc signed). Pass --test to run the unit tests first.
set -euo pipefail
cd "$(dirname "$0")"

# Command Line Tools (without full Xcode) lack the SwiftUI macro plugin that newer SDKs need for @State,
# so use the newest installed SDK where @State is still a plain property wrapper.
if [[ -z "${SDKROOT:-}" && "$(xcode-select -p)" == *CommandLineTools* ]]; then
    for sdk in $(ls -d /Library/Developer/CommandLineTools/SDKs/MacOSX[0-9]*.sdk | sort -rV); do
        frameworks="$sdk/System/Library/Frameworks"
        [[ -d "$frameworks/SwiftUI.framework" ]] || continue
        if ! grep -rqs "macro State" --include='*.swiftinterface' \
            "$frameworks/SwiftUI.framework" "$frameworks/SwiftUICore.framework"; then
            export SDKROOT="$sdk"
            break
        fi
    done
    [[ -n "${SDKROOT:-}" ]] || { echo "No SDK without the SwiftUI State macro found" >&2; exit 1; }
fi
echo "Using SDK ${SDKROOT:-default}"

# Keep build products outside the project: iCloud/File Provider folders (e.g. Desktop) add
# Finder metadata to bundles, which makes codesign fail with "resource fork ... detritus".
SCRATCH="${SCRATCH_PATH:-$HOME/Library/Caches/LastWindowQuit/build}"

if [[ "${1:-}" == "--test" ]]; then
    # Incremental builds with Command Line Tools sometimes lose the Swift Testing macro plugin; pass it explicitly.
    TESTING_PLUGINS="$(dirname "$(xcrun --find swift)")/../lib/swift/host/plugins/testing"
    swift test --scratch-path "$SCRATCH/test" -Xswiftc -plugin-path -Xswiftc "$TESTING_PLUGINS"
fi

swift build -c release --product LastWindowQuit --scratch-path "$SCRATCH/release"
BIN="$(swift build -c release --product LastWindowQuit --scratch-path "$SCRATCH/release" --show-bin-path)/LastWindowQuit"

# Assemble and sign in a temp dir, then copy the signed bundle into ./build.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
APP_STAGE="$STAGE/LastWindowQuit.app"
mkdir -p "$APP_STAGE/Contents/MacOS" "$APP_STAGE/Contents/Resources"
cp "$BIN" "$APP_STAGE/Contents/MacOS/LastWindowQuit"
cp Resources/Info.plist "$APP_STAGE/Contents/Info.plist"
xattr -cr "$APP_STAGE"
codesign --force --sign - --identifier io.github.lastwindowquit.LastWindowQuit "$APP_STAGE"

APP=build/LastWindowQuit.app
rm -rf "$APP"
mkdir -p build
ditto --noextattr "$APP_STAGE" "$APP"
codesign --verify --strict "$APP" || echo "warning: signature check failed for $APP (Finder metadata?); run xattr -cr on it" >&2
echo "Built $APP"
