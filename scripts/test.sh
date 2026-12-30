#!/bin/bash
# Test runner for KeyboardLock.
# Locks the keyboard for a few seconds when the terminal has the permission described in README.md.
# Without it, only the event filter is tested and the live tests are skipped.
# Usage: scripts/test.sh [directory for window snapshots]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_ROOT"

# Exit code Tests/main.swift uses when the live tests could not run.
readonly SKIPPED=77

mkdir -p build
swiftc -swift-version 5 \
    Sources/{CapsLock,PermissionGuide,KeyboardLocker,UpdateChecker,AppDelegate}.swift \
    Tests/main.swift \
    -o build/tests

status=0
build/tests "$@" || status=$?

if [[ "$status" -eq "$SKIPPED" ]]; then
    echo "◎ Live tests skipped: grant this terminal the permission described in README.md to run them"
    exit 0
fi
exit "$status"
