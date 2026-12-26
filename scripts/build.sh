#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
swift build -c release
bin="$(swift build -c release --show-bin-path)"
app="dist/ScreenSalvage CX.app"
stop="dist/Stop ScreenSalvage CX.app"
for bundle in "$app" "$stop"; do
    mkdir -p "$bundle/Contents/"{MacOS,Resources}
    cp Support/Info.plist "$bundle/Contents/Info.plist"
    cp DeskPad-LICENSE.md "$bundle/Contents/Resources/"
done
cp "$bin/Rescue" "$app/Contents/MacOS/Rescue"
plutil -replace CFBundleIdentifier -string org.praxstack.ScreenSalvageCX.Stop "$stop/Contents/Info.plist"
for key in CFBundleName CFBundleDisplayName; do
    plutil -replace "$key" -string "Stop ScreenSalvage CX" "$stop/Contents/Info.plist"
done
swiftc -target arm64-apple-macos15.0 -O Support/Stop.swift -o "$stop/Contents/MacOS/Rescue"
swiftc Support/Icon.swift -o .build/make-icon
for bundle in "$app" "$stop"; do
    mkdir -p .build/Art.iconset
    if [[ "$bundle" == "$stop" ]]; then
        .build/make-icon .build/Art.iconset --stop
    else
        .build/make-icon .build/Art.iconset
    fi
    iconutil -c icns .build/Art.iconset -o "$bundle/Contents/Resources/Art.icns"
    plutil -insert CFBundleIconFile -string Art "$bundle/Contents/Info.plist"
    codesign --force --timestamp=none --sign "${SIGN_IDENTITY:--}" "$bundle"
    codesign --verify --strict "$bundle"
done
