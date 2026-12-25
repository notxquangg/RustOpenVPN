#!/bin/sh
set -eu
cd "$(dirname "$0")"
(cd Rust && cargo build --release --target aarch64-apple-ios)
mkdir -p Libraries
cp Rust/target/aarch64-apple-ios/release/libvpn_catalog.a Libraries/
