#!/usr/bin/env bash
# Builds the compositor of tests/tools/wayland, and runs a program in it: scripts/test-wayland.sh <program> <step>...
# LAYOUT=de,ru is the keyboard. Needs a C compiler, wayland-scanner, wayland-protocols, libwayland-server and libxkbcommon.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/wayland"
mkdir -p "$OUT"
protocols="$(pkg-config --variable=pkgdatadir wayland-protocols)"
names=()
for path in stable/xdg-shell/xdg-shell stable/viewporter/viewporter stable/tablet/tablet-v2 staging/fractional-scale/fractional-scale-v1 \
    staging/cursor-shape/cursor-shape-v1 unstable/xdg-decoration/xdg-decoration-unstable-v1 unstable/text-input/text-input-unstable-v3; do
    name="$(basename "$path")"
    names+=("$OUT/$name.c")
    if [ ! -f "$OUT/$name.c" ]; then
        wayland-scanner server-header "$protocols/$path.xml" "$OUT/$name.h"
        wayland-scanner private-code "$protocols/$path.xml" "$OUT/$name.c"
    fi
done
if [ "$ROOT/tests/tools/wayland/server.c" -nt "$OUT/server" ]; then
    cc -w -I "$OUT" -o "$OUT/server" "$ROOT/tests/tools/wayland/server.c" "${names[@]}" $(pkg-config --cflags --libs wayland-server)
fi
program="$1"
shift
runtime="$(mktemp -d)"
trap 'rm -rf "$runtime"' EXIT
xkbcli compile-keymap --layout "${LAYOUT:-us}" --variant "${VARIANT:-}" >"$runtime/keymap"
export XDG_RUNTIME_DIR="$runtime" WAYLAND_DISPLAY=test
KEYMAP="$runtime/keymap" "$OUT/server" test "$@" &
server=$!
for _ in $(seq 100); do [ -S "$runtime/test" ] && break; sleep 0.01; done
"$program" &
wait $server
wait $! || echo "the program ended with $?"
