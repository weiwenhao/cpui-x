#!/usr/bin/env bash
# Builds the tests in groups and runs each of them in a process of its own. Building the library is nearly all the time a
# test takes, so one program holds many tests, and TEST says which one it runs: TEST=widgets_list_test build/tests/group_1
# tests/widgets/list_test.x is the test widgets_list_test. TEST_FILTER='widgets_*' takes some of the tests, NAX_BIN another compiler, TEST_GROUP=20 fewer tests in a program. A test
# that does not build is reported and left out of its group.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [ -n "${NAX_BIN:-}" ]; then
    NAX="$NAX_BIN"
elif [ -x "$ROOT/.toolchain/nax/bin/nax" ]; then
    NAX="$ROOT/.toolchain/nax/bin/nax"
else
    NAX="$(command -v nax)"
fi
# the windows of macOS are made through the package objc
if [ "$(uname -s)" = Darwin ]; then PATH="$(dirname "$NAX"):$PATH" npkg sync; fi
OUT=build/tests
rm -rf "$OUT"
mkdir -p "$OUT"
passed=0
failed=()

# run_group <program> <test>...
run_group() {
    local program="$1" name log bad
    shift
    for name in "$@"; do
        sed -E 's/^fn main\(\)/pub fn run_test()/' "tests/${name%%_*}/${name#*_}".*x >"$OUT/$name.x"
    done
    # The error names the test that does not build; the others are tried again without it.
    while [ "$#" -gt 0 ]; do
        {
            echo 'import libc'
            for name in "$@"; do echo "import '$name.x' as $name"; done
            echo 'fn main() {'
            echo "    var name = libc.getenv('TEST'.to_cstr())"
            echo '    if name as anyptr == null { return }'
            for name in "$@"; do echo "    if libc.strcmp(name, '$name'.to_cstr()) == 0 { $name.run_test() }"; done
            echo '}'
        } >"$program.x"
        if "$NAX" build -o "$program" "$program.x" >"$program.log" 2>&1; then break; fi
        cat "$program.log"
        bad="$(grep -oE '[a-z0-9_]+_test\.x:[0-9]+' "$program.log" | head -1 | cut -d. -f1 || true)"
        local rest=()
        for name in "$@"; do
            if [ "$name" != "$bad" ]; then rest+=("$name"); fi
        done
        if [ "${#rest[@]}" -eq "$#" ]; then
            failed+=("$@")
            return
        fi
        failed+=("$bad")
        set -- ${rest[@]+"${rest[@]}"}
    done
    for name in "$@"; do
        log="$OUT/$name.log"
        if TEST="$name" perl -e 'alarm 600; exec @ARGV' "$program" >"$log" 2>&1 && scripts/test-output-ok.sh "$log"; then
            passed=$((passed + 1))
            echo "$name: $(grep -E '[0-9]+ passed, 0 failed' "$log")"
        else
            failed+=("$name")
            echo "FAILED: $name"
            tail -30 "$log"
        fi
    done
}

# The more tests in a program, the more memory building it takes: 40 take 12.4 GB on Linux, and over 28 GB with a compiler
# older than nax PR #426.
size="${TEST_GROUP:-40}"
render=()
ui=()
while IFS= read -r file; do
    name="$(basename "$(dirname "$file")")_$(basename "$file")"
    name="${name%%.*}"
    if grep -qE '^import cpui\.' "$file" && ! grep -E '^import cpui\.' "$file" | grep -qvE '^import cpui\.src\.(render|font|image|simd)\b'; then
        render+=("$name")
    else
        ui+=("$name")
    fi
done < <(scripts/test-files.sh)
if [ $((${#render[@]} + ${#ui[@]})) -eq 0 ]; then
    echo "error: no tests matched TEST_FILTER=${TEST_FILTER:-*}" >&2
    exit 1
fi
if [ "${#render[@]}" -gt 0 ]; then run_group "$OUT/group_render" "${render[@]}"; fi
for ((i = 0; i < ${#ui[@]}; i += size)); do
    run_group "$OUT/group_$((i / size + 1))" "${ui[@]:i:size}"
done
echo "$passed tests passed, ${#failed[@]} failed: ${failed[*]-}"
[ "${#failed[@]}" -eq 0 ]
