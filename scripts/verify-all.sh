#!/usr/bin/env bash
# Run every currently available verification on a Mac with the virtual machine of test-windows.sh:
# x-mode-only guard, the suite of macOS, that of objc, cross-built Windows 11 VM suite.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if ! command -v nax >/dev/null 2>&1 && [ -x "$HOME/.local/bin/nax" ]; then
    export PATH="$HOME/.local/bin:$PATH"
fi
scripts/check-x-only.sh
scripts/test.sh
objc/scripts/test.sh
scripts/test-windows.sh
