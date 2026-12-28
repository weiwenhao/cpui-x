#!/usr/bin/env bash
# image_fuzz.sh <seconds> <first seed> <processes> <folder of good files> <new folder for what is found>
# Runs image_fuzz.x, and again from the next seed after a fault. The input of a fault is in f_<seed>, faults has a line of
# each: the seed, the exit status (142 is a hang) and the last line printed. python3 tests/fuzz/image_files.py makes good files.
set -uo pipefail
ulimit -c 0
cd "$(dirname "$0")/../.."
out="$5"
mkdir -p "$out"
"${NAX_BIN:-nax}" build -o "$out/image_fuzz" tests/fuzz/image_fuzz.x || exit 1
FUZZ_FILES="$(find "$4" -type f ! -name '*.py' | sort | tr '\n' ' ')"
export FUZZ_FILES
end=$(($(date +%s) + $1))
run() {
    local seed="$2" state="$out/state_$1" log="$out/log_$1" status place len
    while [ "$(date +%s)" -lt "$end" ]; do
        head -c 311296 /dev/zero >"$state"
        FUZZ_SECONDS=$((end - $(date +%s))) FUZZ_SEED="$seed" FUZZ_STATE="$state" "$out/image_fuzz" >"$log" 2>&1
        status=$?
        if [ "$status" -eq 0 ]; then cat "$log"; return; fi
        read -r seed place len < <(od -An -t d8 -N 24 -w24 "$state")
        tail -c +$((place + 1)) "$state" | head -c "$len" >"$out/f_$seed"
        echo "$seed exit $status $(tail -1 "$log")" | tee -a "$out/faults"
        seed=$((seed + 1))
    done
}
for ((i = 0; i < $3; i++)); do run "$i" $(($2 + i * 50000000)) & done
wait
[ ! -e "$out/faults" ]
