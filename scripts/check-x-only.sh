#!/usr/bin/env bash
# Guard the rewrite constraints: Nax x-mode sources only, no NaxUI dependency.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE_DIRS=()
for dir in core render bench desktop icons notify tests; do
    if [ -d "$ROOT/$dir" ]; then SOURCE_DIRS+=("$ROOT/$dir"); fi
done
if find "${SOURCE_DIRS[@]}" -type f -name '*.n' | grep -q .; then
    echo 'error: .n source found in an x-mode source directory' >&2
    exit 1
fi
if grep -RInE --include='*.x' '^[[:space:]]*import[[:space:]]+naxui|NaxUI' "${SOURCE_DIRS[@]}" >/dev/null; then
    echo 'error: NaxUI reference found in .x sources' >&2
    exit 1
fi
echo "x-only check ok: $(find "${SOURCE_DIRS[@]}" -type f -name '*.x' | wc -l | tr -d ' ') .x files, no .n, no NaxUI"
