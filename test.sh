#!/bin/sh
# Run all unit and native integration tests (the Rust shim must be built first).
set -eu

cd "$(dirname -- "$0")"
blood test "$@"
