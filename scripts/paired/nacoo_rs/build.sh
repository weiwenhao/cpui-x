#!/bin/bash
# build.sh <CPUI 0.4.3 source> <work dir>: builds the Rust twin of examples/nacoo in a copy of CPUI's workspace, with
# its release profile. Three functions the demo calls are private in CPUI; the copy makes them public and changes no more.
set -e
here=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$2"
rsync -a --exclude target --exclude .git "$1/" "$2/"
mkdir -p "$2/tools/nacoo-rs/src"
cp "$here/Cargo.toml" "$2/tools/nacoo-rs/"
cp "$here/src/main.rs" "$2/tools/nacoo-rs/src/"
cd "$2"
perl -0pi -e 's/    pub\(super\) fn bare\(self\)/    pub fn bare(self)/' crates/cpui/src/ui/text_input.rs
perl -0pi -e 's/    pub\(super\) fn push_text\(/    #[allow(missing_docs)]\n    pub fn push_text(/; s/    fn measure\(&self, range/    #[allow(missing_docs)]\n    pub fn measure(&self, range/' crates/cpui/src/ui.rs
cargo build --release -p nacoo-rs --offline
