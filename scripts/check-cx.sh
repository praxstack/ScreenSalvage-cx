#!/bin/bash
# Offscreen, dry session and keyboard ownership checks. No display switch or real key.
set -euo pipefail
cd "$(dirname "$0")/.."
swift test
swift build
bin="$(swift build --show-bin-path)/Rescue"
"$bin" --check-editor
"$bin" --check-recovery
"$bin" --check-lifecycle
xcrun clang -fobjc-arc -ISources/Bridge/include -framework Cocoa -framework Carbon \
  Tests/ShortcutCheck.m -o .build/ShortcutCheck
.build/ShortcutCheck
