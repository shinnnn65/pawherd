#!/bin/zsh
# Build and replace the single local Debug app at /Applications/PawHerd.app.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_SOURCE="$ROOT_DIR/dist/PawHerd-Debug.app"
APP_TARGET="/Applications/PawHerd.app"

BUILD_CONFIG=debug "$ROOT_DIR/scripts/build.sh"

osascript -e 'tell application id "io.github.shinnnn65.pawherd" to quit' 2>/dev/null || true
for _ in {1..20}; do
  pgrep -x PawHerd >/dev/null || break
  sleep 0.25
done
if pgrep -x PawHerd >/dev/null; then
  pkill -x PawHerd
fi

ditto --rsrc --extattr --acl "$APP_SOURCE" "$APP_TARGET"
codesign --force --sign - "$APP_TARGET"
codesign --verify --deep --strict "$APP_TARGET"

python3 -c 'import pathlib, shutil, sys; shutil.rmtree(pathlib.Path(sys.argv[1]), ignore_errors=True)' "$APP_SOURCE"
open "$APP_TARGET"
echo "✅ 已替换并启动本地 Debug 版: $APP_TARGET"
