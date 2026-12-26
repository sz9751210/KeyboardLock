#!/bin/zsh
# 執行測試。會短暫鎖住鍵盤幾秒；執行的終端機需有「輔助使用」權限，否則略過攔截測試。
set -euo pipefail
cd "${0:A:h}"
mkdir -p build
swiftc -swift-version 5 Sources/KeyboardLocker.swift Sources/AppDelegate.swift Tests/main.swift -o build/tests
build/tests "$@"
