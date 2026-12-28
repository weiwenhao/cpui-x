#!/usr/bin/env bash
set -euo pipefail
log="$1"
if ! awk '
    /[0-9]+ passed, [0-9]+ failed/ {
        count++
        if ($0 ~ /^([^:]+: )?[1-9][0-9]* passed, 0 failed[[:space:]]*$/) valid++
    }
    END { exit !(count == 1 && valid == 1) }
' "$log"; then
    echo 'error: expected one nonempty test summary with zero failures' >&2
    exit 1
fi
