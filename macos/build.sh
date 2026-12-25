#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
app="$out/bundle/QuickTranslateOverlay.app"
exe="$app/Contents/MacOS/QuickTranslateOverlay"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$out/AppIcon.iconset"
cp Info.plist "$app/Contents/Info.plist"
plutil -lint "$app/Contents/Info.plist"
swiftc -swift-version 5 Translator.swift Tests.swift -o "$out/checks"
"$out/checks"
swift Icon.swift "$out/AppIcon.iconset"
iconutil -c icns "$out/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
for arch in arm64 x86_64; do
    swiftc -swift-version 5 -O -target "$arch-apple-macosx13.0" \
        App.swift Settings.swift Selection.swift Translator.swift -o "$out/$arch"
done
lipo -create "$out/arm64" "$out/x86_64" -output "$exe"
lipo -verify_arch arm64 x86_64 "$exe"
file "$exe"
codesign --force --sign - --timestamp=none "$app"
codesign --verify --deep --strict --verbose=2 "$app"
cp 使用说明.txt "$out/bundle/"
if LC_ALL=C grep -arEq 'sk-[A-Za-z0-9_-]{16,}|gh[pousr]_[A-Za-z0-9]{20,}|BEGIN [A-Z ]*PRIVATE[ ]KEY' "$out/bundle" ./*.swift; then
    echo 'Unexpected credential pattern' >&2
    exit 1
fi
zip="$PWD/QuickTranslateOverlay_macOS_Universal.zip"
ditto -c -k --norsrc "$out/bundle" "$zip"
unzip -t "$zip"
ditto -x -k "$zip" "$out/check"
restored="$out/check/QuickTranslateOverlay.app"
codesign --verify --deep --strict "$restored"
if [[ "${1:-}" == "--smoke-test" ]]; then
    "$restored/Contents/MacOS/QuickTranslateOverlay" --smoke-test
fi
shasum -a 256 "$zip"
