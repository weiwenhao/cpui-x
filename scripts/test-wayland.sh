#!/usr/bin/env bash
# Builds the compositor of tests/tools/wayland, and runs a program in it: scripts/test-wayland.sh <program> <step>...
# LAYOUT=de,ru is the keyboard. Without arguments it runs the cases at the end, with NAX_BIN or the nax there is. Needs a C compiler, wayland-scanner, wayland-protocols, libwayland-server and libxkbcommon.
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

# run <program> <step>...
run() (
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
)
if [ $# -gt 0 ]; then
    run "$@"
    exit
fi

cd "$ROOT"
nax="${NAX_BIN:-nax}"
"$nax" build -o "$OUT/counter" examples/counter.x
"$nax" build -o "$OUT/windows" tests/tools/wayland/windows.x
failed=0
# check <what> <times> <line> <program> <step>...: the line comes so many times, and nothing goes wrong.
check() {
    local what="$1" times="$2" line="$3" log="$OUT/case.log"
    shift 3
    run "$OUT/$1" "${@:2}" >"$log" 2>&1 || true
    if [ "$(grep -cxF -- "$line" "$log")" = "$times" ] && ! grep -q 'ERROR\|the program ended with' "$log"; then
        echo "passed: $what"
    else
        echo "FAILED: $what, not $times times: $line"
        cat "$log"
        failed=1
    fi
}
field=(enter,130,120 click focus)
copy=(mods,4 key,30 key,46 mods,0 wait,100)
check "typing and copying" 1 "pasted 2 bytes: ab" counter "${field[@]}" key,30 key,48 "${copy[@]}" paste close
DECORATION=1 check "the compositor takes over the title bar under the pointer" 1 "program ended" \
    counter part,8,100,10 move,110,10 decorate,2 move,112,10 click close
check "repeating ends while a key is held" 1 "pasted 1 bytes: a" \
    counter "${field[@]}" repeat,25,200 hold,30,100 repeat,0,0 wait,300 release,30 "${copy[@]}" paste close
check "a late request for a text copied before" 1 "pasted 1 bytes: a" \
    counter "${field[@]}" key,30 "${copy[@]}" mods,4 late,46 mods,0 wait,100 paste close
check "a late keymap for a keyboard that is gone" 1 "pasted 1 bytes: a" \
    counter "${field[@]}" replug focus key,30 "${copy[@]}" paste close
check "a click that commits what was composed" 1 "pasted 2 bytes: ab" \
    counter "${field[@]}" preedit,ab,2,2 pick,60,80,ab wait,100 enter,130,120 click "${copy[@]}" paste close
check "a click in the input while composing" 2 "text on" \
    counter "${field[@]}" preedit,ab,2,2 click wait,100 close
DECORATION=1 check "the window menu under the pointer" 1 "window menu 100 -25" counter part,8,100,10 rclick close
DECORATION=1 check "a window as small as its title bar" 1 "window 160x1 in 160x1 geometry 0 -35 160 36" \
    counter size,160,35,4 wait,100 save,/dev/null close
check "input methods in a second window" 2 "text on" windows focus close focus close
check "what was meant for a closed window" 1 "window 2 focus" windows close,2 focus close
exit $failed
