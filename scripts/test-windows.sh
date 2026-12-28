#!/usr/bin/env bash
# Builds every test for Windows x64 on a Mac and runs it in a virtual machine of Parallels, which reads the programs from a
# folder both share. NAX_ROOT is a nax with lib/windows_amd64.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
: "${NAX_ROOT:?a nax with lib/windows_amd64}"
export NAX_ROOT
NAX="${NAX_BIN:-$NAX_ROOT/bin/nax}"
VM="${WINDOWS_VM:-Windows 11}"
SHARED="${WINDOWS_SHARED:-$HOME/Desktop/cpui-win-test}"      # on the Mac
SEEN_AS="${WINDOWS_SHARED_AS:-Z:\\Desktop\\cpui-win-test}"   # in the virtual machine
OUT=build/tests-windows
mkdir -p "$OUT" "$SHARED"
passed=0
failed=()
while IFS= read -r file; do
    name="$(basename "$(dirname "$file")")_$(basename "${file%.x}")"
    if ! "$NAX" build --target windows_amd64 -o "$OUT/$name.exe" "$file" >"$OUT/$name.log" 2>&1; then
        echo "DOES NOT BUILD: $name"
        head -20 "$OUT/$name.log"
        failed+=("$name")
        continue
    fi
    cp "$OUT/$name.exe" "$SHARED/"
    if prlctl exec "$VM" --current-user cmd /c "$SEEN_AS\\$name.exe" >"$OUT/$name.log" 2>&1 && scripts/test-output-ok.sh "$OUT/$name.log"; then
        passed=$((passed + 1))
        echo "$name: $(grep -E '[0-9]+ passed, 0 failed' "$OUT/$name.log")"
    else
        failed+=("$name")
        echo "FAILED: $name"
        tail -10 "$OUT/$name.log"
    fi
done < <(TEST_SYSTEM=windows scripts/test-files.sh)
echo "$passed tests passed, ${#failed[@]} failed: ${failed[*]-}"
[ "${#failed[@]}" -eq 0 ]
