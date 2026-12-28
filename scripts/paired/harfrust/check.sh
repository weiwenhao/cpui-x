#!/usr/bin/env bash
set -euo pipefail

root=$(cd "$(dirname "$0")/../../.." && pwd)
probe="$root/scripts/paired/harfrust"
if [[ $# == 0 ]]; then
    set -- /System/Library/Fonts/Supplemental/{Arial,"Arial Bold","Arial Unicode","Times New Roman"}.ttf
fi
work=$(mktemp -d "${TMPDIR:-/tmp}/cpui-shaping.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
mkdir "$work/build"
cp "$probe/Cargo.toml" "$probe/reference.rs" "$work/"
export CARGO_TARGET_DIR="${CARGO_TARGET_DIR:-$root/build/harfrust-reference}"
(cd "$root" && cargo build --quiet --manifest-path "$work/Cargo.toml")
(cd "$root" && "${NAX_BIN:-nax}" build -o "$work/shaping" "$probe/compare.x")
for font in "$@"; do
    cp "$font" "$work/build/shaping.ttf"
    (cd "$root" && "$CARGO_TARGET_DIR/debug/shaping-reference" "$work/build/shaping.ttf") > "$work/reference"
    (cd "$work" && ./shaping) > "$work/actual"
    printf '%s\n' "$font"
    grep -q '^LeftToRight ' "$work/reference"
    grep -q '^RightToLeft ' "$work/reference"
    diff -u "$work/reference" "$work/actual"
    awk '/^[0-9]/ {glyphs++} /^(RightToLeft|LeftToRight) / {runs++} END {print runs, "runs,", glyphs, "glyphs matched"; if (!glyphs) exit 1}' "$work/actual"
done
