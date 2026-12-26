#!/bin/zsh
# 編譯並打包成 build/KeyboardLock.app
set -euo pipefail
cd "${0:A:h}"
APP=build/KeyboardLock.app
mkdir -p $APP/Contents/MacOS
swiftc -O -swift-version 5 -target "$(uname -m)-apple-macos13.0" Sources/*.swift -o $APP/Contents/MacOS/KeyboardLock
cp Info.plist $APP/Contents/Info.plist
codesign --force --sign - $APP
echo "完成：$PWD/$APP"
