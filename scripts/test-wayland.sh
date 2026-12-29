#!/usr/bin/env bash
# Builds the compositor of tests/tools/wayland, and runs a program in it: scripts/test-wayland.sh <program> <step>...
# LAYOUT=de,ru is the keyboard. Without arguments it runs the cases at the end, with NAX_BIN or the nax there is. Needs a C compiler, wayland-scanner, wayland-protocols, libwayland-server, libxkbcommon, dbus and Python's dbus and gi.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/wayland"
mkdir -p "$OUT"
protocols="$(pkg-config --variable=pkgdatadir wayland-protocols)"
names=()
for path in stable/xdg-shell/xdg-shell stable/viewporter/viewporter stable/tablet/tablet-v2 staging/fractional-scale/fractional-scale-v1 \
    staging/cursor-shape/cursor-shape-v1 unstable/xdg-decoration/xdg-decoration-unstable-v1 unstable/text-input/text-input-unstable-v3 \
    unstable/xdg-foreign/xdg-foreign-unstable-v2 unstable/xdg-output/xdg-output-unstable-v1 staging/ext-background-effect/ext-background-effect-v1 \
    staging/ext-data-control/ext-data-control-v1 "$ROOT"/tests/tools/wayland/protocols/*.xml; do
    name="$(basename "$path" .xml)"
    names+=("$OUT/$name.c")
    [ -f "$path" ] || path="$protocols/$path.xml"
    if [ ! -f "$OUT/$name.c" ]; then
        wayland-scanner server-header "$path" "$OUT/$name.h"
        wayland-scanner private-code "$path" "$OUT/$name.c"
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
"$nax" build -o "$OUT/dialogs" tests/tools/wayland/dialogs.x
"$nax" build -o "$OUT/layer" tests/tools/wayland/layer.x
"$nax" build -o "$OUT/screens" tests/tools/wayland/screens.x
"$nax" build -o "$OUT/clipboard" tests/tools/wayland/clipboard.x
"$nax" build -o "$OUT/programs" tests/tools/wayland/programs.x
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

# says <program> <what> <lines> <step>...: what is said is these lines and no other, but for what the engine does with any window.
says() {
    local program="$1" what="$2" lines="$3" log="$OUT/case.log"
    shift 3
    run "$OUT/$program" "$@" >"$log" 2>&1 || true
    if diff <(echo "$lines") <(grep -v '^first frame\|^smallest\|^largest\|^cursor\|^buffer scale' "$log"); then echo "passed: $what"; else echo "FAILED: $what"; failed=1; fi
}

# The clipboard as managers of it have it, without the keyboard; then as other programs have it.
picture="$OUT/picture.png"
python3 - "$picture" <<'END'
import struct, sys, zlib
part = lambda kind, data: struct.pack('>I', len(data)) + kind + data + struct.pack('>I', zlib.crc32(kind + data))
open(sys.argv[1], 'wb').write(b'\x89PNG\r\n\x1a\n' + part(b'IHDR', struct.pack('>IIBBBBB', 3, 2, 8, 2, 0, 0, 0)) + part(b'IDAT', zlib.compress(bytes(20))) + part(b'IEND', b''))
END
copies=(offer,text/plain,ab wait,100 "offer,image/png,@$picture" wait,100 offer,text/plain,/x,text/uri-list,file:///x wait,100
    offer,text/plain,pw,x-kde-passwordManagerHint,secret wait,100)
said="asked for text/plain
text ab
asked for image/png
image 3 2
asked for text/uri-list
files file:///x
asked for text/plain
text /x
a secret"
own="offers image/png
copied
pasted $(stat -c %s "$picture") bytes: $(printf '\x89PNG|/\x1a/')
offers text/uri-list
offers x-special/gnome-copied-files
offers text/plain;charset=utf-8
offers UTF8_STRING
offers text/plain
copied
pasted 26 bytes: file:///a%20b|/file:///c|/
pasted 31 bytes: copy/file:///a%20b|/file:///c|/
pasted 7 bytes: /a b//c
offers text/plain;charset=utf-8
offers UTF8_STRING
offers text/plain
copied
pasted 3 bytes: own"
clicks=(enter,10,10 click wait,100 paste,image/png click wait,100 paste,text/uri-list paste,x-special/gnome-copied-files paste click wait,100 paste)
says clipboard "every copy, and copying, without the keyboard" "watched with ext_data_control_manager_v1
told of all true
$said
$own
no longer watched
program ended" "${copies[@]}" "${clicks[@]}" close
HIDE=ext_data_control_manager_v1 says clipboard "the same with wlroots' protocol" "watched with zwlr_data_control_manager_v1
told of all true
$said
no longer watched
program ended" "${copies[@]}" close
HIDE=ext_data_control_manager_v1,zwlr_data_control_manager_v1 says clipboard "the same as an ordinary program" "told of all false
$said
$own
program ended" focus "${copies[@]}" "${clicks[@]}" close

says programs "the windows of other programs, and a key pressed for one" "told true
one false
two true
2 windows
one false
two true
three false
3 windows
one true
two false
three false
3 windows
one true
two false
three false
3 windows
activate one
close three
keymap key <K> { [ v ] }; }; };
key 47 down with 5
key 47 up with 5
pressed true
keymap key <K> { [ v ] }; }; };
key 47 down with 5
key 47 up with 5
pressed true
one true
three false
2 windows
windows no longer watched
program ended" program,one program,two active,1 enter,10,10 click program,three wait,100 active,0 wait,100 click wait,100 gone,1 wait,100 click program,four wait,100 close
HIDE=zwlr_foreign_toplevel_manager_v1,zwp_virtual_keyboard_manager_v1 says programs "a compositor that has neither" "told false
0 windows
pressed false
pressed false
program ended" enter,10,10 click click click wait,50 close

# The screens.
says screens "two screens, the second comes and goes" "screen 0 0 2400 1500 scale 1.500000
changed
screen 0 0 2400 1500 scale 1.500000
screen 1600 0 1080 1920 scale 1.000000
screen 0 0 2400 1500 scale 1.500000
screen 1600 0 1080 1920 scale 1.000000
on the one at 1600 0
changed
screen 0 0 2400 1500 scale 1.500000
program ended" screen wait,100 on,1 enter,10,10 click screen wait,100 close
HIDE=zxdg_output_manager_v1 says screens "a compositor that tells no size in points" "screen 0 0 2400 1500 scale 2.000000
program ended" wait,50 close

# A window over all others: lines <what> <the lines that must come, in this order> <step>...
over() {
    local what="$1" lines="$2" log="$OUT/case.log"
    shift 2
    run "$OUT/layer" "$@" >"$log" 2>&1 || true
    # When it is woken by its own file is not in order with what the compositor says.
    if diff <(echo "$lines") <(grep -v '^first frame after\|^cursor\|^app id\|^smallest\|^largest\|^woken' "$log") && grep -q '^woken' "$log"; then echo "passed: $what"; else echo "FAILED: $what"; failed=1; fi
}
shown="layer 3 named cpui-layer
layer size 200x100
anchor 1
margins 0 40
keyboard mode 2
blur, last 0 8 200 84
first frame 200x100 transparent
grab"
over "a window over all others: it leaves with the keyboard, comes back larger, and goes to another screen" "$shown
focus
blur
${shown//100/150}
${shown//100/150}
focus
anchor 5
margins 10 20
layer size 200x180
keyboard mode 0
keyboard mode 1
keyboard mode 2
grab
click 0 10
program ended" focus elsewhere wait,200 unplug wait,200 focus key,57 wait,100 enter,0,10 click wait,200 
refused="$(grep -v 'first frame\|grab' <<<"$shown")"
over "a window over all others waits for a screen when there is none" "$shown
$refused
$shown
click 0 10
program ended" dark wait,300 dark wait,200 enter,0,10 click wait,200
HIDE=zwlr_layer_shell_v1 over "the same without layers" "blur, last 0 8 200 84
first frame 200x100 transparent
focus
click 0 10
program ended" focus enter,0,10 click wait,200

# File dialogs, with a stand-in for the desktop portal on a bus of their own.
cat >"$OUT/dialogs-portal" <<END
#!/usr/bin/env bash
exec dbus-run-session -- bash -c 'python3 tests/tools/wayland/portal.py > >(tee "$OUT/portal.log") & until grep -q ready "$OUT/portal.log"; do sleep 0.02; done; "$OUT/dialogs"; kill %1'
END
chmod +x "$OUT/dialogs-portal"
sort >"$OUT/expected.log" <<'END'
dark true text 1.500000
open over wayland:window 图 b current_folder=b'/tmp/\xe5\x9b\xbe\x00' filters=[('Pictures', [(0, '*.[pP][nN][gG]'), (0, '*.[jJ][pP]2')])] multiple=1
no longer exported
dialog 1 outcome 1 paths 2
path /tmp/图/图 b
path /tmp/图/图 b2
open over wayland:window folder directory=1
no longer exported
dialog 2 outcome 1 paths 1
path /folder
save over wayland:window Save File current_name=a.txt
no longer exported
dialog 3 outcome 2 paths 0
open over wayland:window fail
no longer exported
dialog 4 outcome 3 paths 0
dark false text 1.250000
END
# dialogs <what> <step>...
dialogs() {
    local what="$1"
    shift
    rm -f "$OUT/portal.log"
    run "$OUT/dialogs-portal" "$@" >"$OUT/case.log" 2>&1 || true
    if grep -E '^(dark|open|save|dialog|path|no longer|ERROR|the program ended)' "$OUT/case.log" | sort | diff "$OUT/expected.log" -; then
        echo "passed: $what"
    else
        echo "FAILED: $what"
        failed=1
    fi
}
dialogs "file dialogs" wait,800 close
# A layer is no parent for them.
sed -i 's/over wayland:window/over nothing/; /^no longer exported/d' "$OUT/expected.log"
sort -o "$OUT/expected.log" "$OUT/expected.log"
LAYER=1 dialogs "file dialogs from a window over all others" wait,800
exit $failed
