#!/bin/sh
# Build the native shim and the demo, then launch it. On macOS the demo is
# bundled as a .app (Dock icon, app menu, window activation); on Linux the
# built binary runs directly.
set -eu

cd "$(dirname -- "$0")"
./build.sh

if [ "$(uname -s)" = "Darwin" ]; then
    ./tools/make-app.sh demo "Blood GPUI Demo" io.github.gmlewis.blood-gpui.demo demo
    ./tools/make-app.sh hello "Blood GPUI Hello" io.github.gmlewis.blood-gpui.hello hello
    open "_build/apps/Blood GPUI Demo.app"
else
    exec ./_build/demo "$@"
fi
