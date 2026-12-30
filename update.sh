#!/bin/sh
# Rebuild the shim and run the full check/test/build loop.
set -eu

cd "$(dirname -- "$0")"
(cd native/gpui_shim && cargo build --release)
blood check
blood test
./build.sh
