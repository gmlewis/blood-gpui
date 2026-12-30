#!/bin/sh
# Build the Rust GPUI shim, then build the Blood examples against it.
set -eu

cd "$(dirname -- "$0")"

(cd native/gpui_shim && cargo build --release)

mkdir -p _build
blood build gpui.hello.main -o _build/hello
blood build gpui.demo.main -o _build/demo
