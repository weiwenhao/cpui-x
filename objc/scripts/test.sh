#!/bin/sh
# Builds and runs the tests, and builds the examples. NAX=path takes another compiler.
cd "$(dirname "$0")/.." || exit 1
nax="${NAX:-nax}"
mkdir -p build
failed=0
for file in tests/*.x examples/*.x; do
    program=build/$(basename "$file" .x)
    if "$nax" build -o "$program" "$file" && { [ "${file%/*}" = examples ] || "$program"; }; then
        echo "ok    $file"
    else
        echo "FAIL  $file"
        failed=1
    fi
done
exit $failed
