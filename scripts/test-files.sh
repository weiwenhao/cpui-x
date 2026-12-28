#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
pattern="${TEST_FILTER:-*}"
find "$ROOT/tests" -type f -name '*_test.x' -print | sort | while IFS= read -r test_file; do
    name="$(basename "${test_file%.x}")"
    if [[ "$name" == $pattern ]]; then
        printf '%s\n' "$test_file"
    fi
done
