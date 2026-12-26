#!/bin/bash
# Release packager for KeyboardLock.
# Builds a universal app (Apple Silicon and Intel) and zips it into build/release.
# Leaves build/KeyboardLock.app untouched and publishes nothing.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_ROOT"

readonly OUT="build/release"
readonly APP="$OUT/KeyboardLock.app"
readonly MIN_MACOS="13.0"
VERSION="$(plutil -extract CFBundleShortVersionString raw Resources/Info.plist)"
readonly VERSION
readonly ZIP="KeyboardLock-$VERSION.zip"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
for arch in arm64 x86_64; do
    swiftc -O -swift-version 5 \
        -target "$arch-apple-macos$MIN_MACOS" \
        Sources/*.swift \
        -o "$OUT/KeyboardLock-$arch"
done
lipo -create "$OUT/KeyboardLock-arm64" "$OUT/KeyboardLock-x86_64" \
    -output "$APP/Contents/MacOS/KeyboardLock"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"

rm -f "$OUT/$ZIP"
ditto -c -k --keepParent "$APP" "$OUT/$ZIP"
(cd "$OUT" && shasum -a 256 "$ZIP" > "$ZIP.sha256")

echo "✓ Packaged $PROJECT_ROOT/$OUT/$ZIP"
