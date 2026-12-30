#!/bin/sh
# Build the native shim and the demo, then launch the demo as a proper macOS
# .app bundle (proper Dock icon, app menu and window activation).
set -eu

cd "$(dirname -- "$0")"
./build.sh

if [ "$(uname -s)" = "Darwin" ]; then
    ./tools/make-app.sh demo "Blood GPUI Demo" io.github.gmlewis.blood-gpui.demo demo
    ./tools/make-app.sh hello "Blood GPUI Hello" io.github.gmlewis.blood-gpui.hello hello
    open "_build/apps/Blood GPUI Demo.app"
else
    echo "run.sh: opening the macOS .app bundle is macOS-only; run _build/demo directly" >&2
    exit 1
fi
