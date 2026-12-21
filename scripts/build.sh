#!/bin/zsh
# 编译并打包 PawHerd.app，提供 Dock 图标和菜单栏入口。
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

if [[ $# -eq 1 && "$1" == --official ]]; then
  shift # Legacy alias for the single public build
elif [[ $# -gt 0 ]]; then
  echo "Usage: ./scripts/build.sh" >&2
  exit 2
fi

VERSION="1.3.3"
BUILD_NUMBER="21"
BUILD_CONFIG="${BUILD_CONFIG:-release}"
BUILD_DIR="${SCRATCH_PATH:-$ROOT_DIR/.build}"

if [[ "$BUILD_CONFIG" != "release" && "$BUILD_CONFIG" != "debug" ]]; then
  echo "❌ 不支持的 BUILD_CONFIG: $BUILD_CONFIG（仅支持 release 或 debug）" >&2
  exit 1
fi

if [[ -n "${SCRATCH_PATH:-}" ]]; then
  swift build -c "$BUILD_CONFIG" --scratch-path "$BUILD_DIR" ${=SWIFT_BUILD_FLAGS:-}
else
  swift build -c "$BUILD_CONFIG" ${=SWIFT_BUILD_FLAGS:-}
fi

if [[ "$BUILD_CONFIG" == "debug" ]]; then
  APP_DIR="$ROOT_DIR/dist/PawHerd-Debug.app"
else
  APP_DIR="$ROOT_DIR/dist/PawHerd.app"
fi
rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"
cp "$BUILD_DIR/$BUILD_CONFIG/PawHerd" "$APP_DIR/Contents/MacOS/PawHerd"
cp -R "$ROOT_DIR/Sources/PawHerd/Resources/Props" "$APP_DIR/Contents/Resources/Props"
cp -R "$ROOT_DIR/Sources/PawHerd/Resources/Achievements" "$APP_DIR/Contents/Resources/Achievements"
if [[ -d "$ROOT_DIR/Sources/PawHerd/Resources/Sounds" ]]; then
  cp -R "$ROOT_DIR/Sources/PawHerd/Resources/Sounds" "$APP_DIR/Contents/Resources/Sounds"
fi
cp "$ROOT_DIR/LICENSE" "$APP_DIR/Contents/Resources/LICENSE"
"$ROOT_DIR/scripts/build-app-icon.sh" \
  "$ROOT_DIR/Sources/PawHerd/Resources/AppIconSource.png" \
  "$APP_DIR/Contents/Resources/AppIcon.icns"

cat > "$APP_DIR/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>PawHerd</string>
  <key>CFBundleDisplayName</key>
  <string>PawHerd</string>
  <key>CFBundleIdentifier</key>
  <string>io.github.shinnnn65.pawherd</string>
  <key>CFBundleExecutable</key>
  <string>PawHerd</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon.icns</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>${VERSION}</string>
  <key>CFBundleVersion</key>
  <string>${BUILD_NUMBER}</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
EOF

codesign --force --sign - "$APP_DIR"
echo "✅ 已打包: $APP_DIR ($VERSION)"
