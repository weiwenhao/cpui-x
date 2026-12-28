#!/bin/bash
# build.sh <CPUI 0.4.3 source> <work dir>: builds the Rust half of screens.x in a copy of CPUI's workspace, with its
# release profile, and nothing in CPUI changed.
set -e
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$2"
rsync -a --exclude target --exclude .git "$1/" "$2/"
mkdir -p "$2/tools/ui-scenes/src"
cp "$here/Cargo.toml" "$2/tools/ui-scenes/"
cp "$here/src/main.rs" "$2/tools/ui-scenes/src/"
cd "$2"
cargo ${3:-build} --release -p ui-scenes --offline
