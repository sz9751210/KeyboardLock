#!/bin/bash
# Build script for KeyboardLock.
# Compiles the sources and packages build/KeyboardLock.app with an ad-hoc signature.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_ROOT"

readonly APP="build/KeyboardLock.app"
readonly MIN_MACOS="13.0"

mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -swift-version 5 \
    -target "$(uname -m)-apple-macos$MIN_MACOS" \
    Sources/*.swift \
    -o "$APP/Contents/MacOS/KeyboardLock"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"

echo "✓ Built $PROJECT_ROOT/$APP"
