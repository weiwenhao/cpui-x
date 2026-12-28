#!/usr/bin/env bash
# Cross-build every cpui-x test for Windows x64 on a Mac and run it
# in the Parallels Windows 11 VM through the shared Desktop folder.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
if [ -z "${NAX_ROOT:-}" ]; then
    if [ -d "$ROOT/.toolchain/nax/lib/windows_amd64" ]; then
        NAX_ROOT="$ROOT/.toolchain/nax"
    elif [ -d "$HOME/Code/cpui-x/.toolchain/nax/lib/windows_amd64" ]; then
        NAX_ROOT="$HOME/Code/cpui-x/.toolchain/nax"
    else
        echo "error: set NAX_ROOT to a Nax toolchain with lib/windows_amd64" >&2
        exit 1
    fi
fi
NAX="${NAX_BIN:-$NAX_ROOT/bin/nax}"
PRLCTL="${PRLCTL:-/usr/local/bin/prlctl}"
VM="${CPUI_WIN_VM:-Windows 11}"
SHARE="${CPUI_WIN_SHARE:-$HOME/Desktop/cpui-win-test}"
mkdir -p build-win "$SHARE"
TEST_FILES=()
while IFS= read -r test_file; do TEST_FILES+=("$test_file"); done < <(TEST_SYSTEM=windows "$ROOT/scripts/test-files.sh")
if [ "${#TEST_FILES[@]}" -eq 0 ]; then
    echo "error: no tests matched TEST_FILTER=${TEST_FILTER:-*}" >&2
    exit 1
fi
failed=0
total=0
for t in "${TEST_FILES[@]}"; do
    name="$(basename "${t%.x}")"
    if ! NAX_ROOT="$NAX_ROOT" "$NAX" build --target windows_amd64 -o "build-win/$name.exe" "$t" >/tmp/cpui-x-win-build.log 2>&1; then
        echo "BUILD FAIL: $name"
        head -20 /tmp/cpui-x-win-build.log
        failed=$((failed + 1))
        continue
    fi
    cp "build-win/$name.exe" "$SHARE/$name.exe"
    runok=0
    for attempt in 1 2 3; do
        if "$PRLCTL" exec "$VM" --current-user cmd /c "Z:\\Desktop\\cpui-win-test\\$name.exe" >/tmp/cpui-x-win-run.log 2>&1; then
            runok=1
            break
        fi
        if grep -q 'PrlJob_Get' /tmp/cpui-x-win-run.log; then
            sleep 2
            continue
        fi
        break
    done
    if [ "$runok" -eq 1 ]; then
        if "$ROOT/scripts/test-output-ok.sh" /tmp/cpui-x-win-run.log; then
            line="$(grep -E '[0-9]+ passed, [0-9]+ failed' /tmp/cpui-x-win-run.log | tail -1)"
            echo "$name: $line"
            total=$((total + 1))
        else
            echo "RUN FAIL: $name"
            cat /tmp/cpui-x-win-run.log | tail -10
            failed=$((failed + 1))
        fi
    else
        echo "RUN FAIL: $name"
        tail -10 /tmp/cpui-x-win-run.log
        failed=$((failed + 1))
    fi
done
echo "windows suites passed: $total, failed: $failed"
[ "$failed" -eq 0 ]
