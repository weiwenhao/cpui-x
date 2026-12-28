#!/usr/bin/env bash
# The tests of a system: all *_test.x but those that begin with the #!target of another. TEST_SYSTEM names another system than this one,
# TEST_FILTER='widgets_*' takes those whose folder and name fit it.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
system="${TEST_SYSTEM:-$(uname -s | tr '[:upper:]' '[:lower:]')}"
pattern="${TEST_FILTER:-*}"
find "$ROOT/tests" -type f -name '*_test.x' -print | sort | while IFS= read -r test_file; do
    if head -1 "$test_file" | grep '^#!target' | grep -qvw "$system"; then continue; fi
    name="$(basename "$(dirname "$test_file")")_$(basename "$test_file")"
    if [[ "${name%%.*}" == $pattern ]]; then
        printf '%s\n' "$test_file"
    fi
done
