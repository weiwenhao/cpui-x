#!/usr/bin/env bash
# The tests of a system: tests/*_test.x are for all, tests/*_test.darwin.x for macOS alone. TEST_SYSTEM names another system
# than this one, TEST_FILTER='it_*' takes some of them.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
system="${TEST_SYSTEM:-$(uname -s | tr '[:upper:]' '[:lower:]')}"
pattern="${TEST_FILTER:-*}"
find "$ROOT/tests" -type f \( -name '*_test.x' -o -name "*_test.$system.x" \) -print | sort | while IFS= read -r test_file; do
    name="$(basename "$test_file")"
    if [[ "${name%%.*}" == $pattern ]]; then
        printf '%s\n' "$test_file"
    fi
done
