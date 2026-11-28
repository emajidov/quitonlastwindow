#!/bin/bash
# Builds a universal QuitOnLastWindow.app (ad-hoc signed) plus QuitOnLastWindow.dmg and QuitOnLastWindow.zip into ./build.
# Pass --test to run the unit tests first.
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
SCRATCH="${SCRATCH_PATH:-$HOME/Library/Caches/QuitOnLastWindow/build}"

if [[ "${1:-}" == "--test" ]]; then
    # Incremental builds with Command Line Tools sometimes lose the Swift Testing macro plugin; pass it explicitly.
    TESTING_PLUGINS="$(dirname "$(xcrun --find swift)")/../lib/swift/host/plugins/testing"
    swift test --scratch-path "$SCRATCH/test" -Xswiftc -plugin-path -Xswiftc "$TESTING_PLUGINS"
fi

# Universal binary so the app runs on both Apple silicon and Intel Macs.
BINS=()
for arch in arm64 x86_64; do
    args=(-c release --product QuitOnLastWindow --triple "$arch-apple-macosx13.0" --scratch-path "$SCRATCH/$arch")
    swift build "${args[@]}"
    BINS+=("$(swift build "${args[@]}" --show-bin-path)/QuitOnLastWindow")
done

# Assemble and sign in a temp dir, then copy the signed bundle into ./build.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
APP_STAGE="$STAGE/QuitOnLastWindow.app"
mkdir -p "$APP_STAGE/Contents/MacOS" "$APP_STAGE/Contents/Resources"
lipo -create -output "$APP_STAGE/Contents/MacOS/QuitOnLastWindow" "${BINS[@]}"
cp Resources/Info.plist "$APP_STAGE/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP_STAGE/Contents/Resources/AppIcon.icns"
xattr -cr "$APP_STAGE"
codesign --force --sign - --identifier io.github.quitonlastwindow.QuitOnLastWindow "$APP_STAGE"

# Downloadable packages: a drag-to-Applications disk image and a zip.
DMG_STAGE="$STAGE/dmg"
mkdir -p "$DMG_STAGE"
ditto --noextattr "$APP_STAGE" "$DMG_STAGE/QuitOnLastWindow.app"
ln -s /Applications "$DMG_STAGE/Applications"

mkdir -p build
APP=build/QuitOnLastWindow.app
DMG=build/QuitOnLastWindow.dmg
ZIP=build/QuitOnLastWindow.zip
rm -rf "$APP" "$DMG" "$ZIP"
hdiutil create -quiet -volname QuitOnLastWindow -srcfolder "$DMG_STAGE" -fs HFS+ -format UDZO -ov "$DMG"
ditto -c -k --keepParent "$APP_STAGE" "$ZIP"
ditto --noextattr "$APP_STAGE" "$APP"
codesign --verify --strict "$APP" || echo "warning: signature check failed for $APP (Finder metadata?); run xattr -cr on it" >&2
echo "Built $APP"
echo "Built $DMG"
echo "Built $ZIP"
