#!/bin/zsh
# 生成用于发布到 GitHub Releases 的两个标准产物：
# 1. dist/PawHerd-<version>-macos.dmg （带 Applications 拖拽快捷方式的安装镜像）
# 2. dist/PawHerd-macos.zip           （供应用内一键自动热更新下载替换）
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

BUILD_CONFIG=release "$ROOT_DIR/scripts/build.sh"

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$ROOT_DIR/dist/PawHerd.app/Contents/Info.plist")
ZIP_OUT="$ROOT_DIR/dist/PawHerd-macos.zip"
DMG_OUT="$ROOT_DIR/dist/PawHerd-${VERSION}-macos.dmg"
STAGE_DIR="$ROOT_DIR/dist/dmg-stage"

rm -f "$ZIP_OUT" "$DMG_OUT"
rm -rf "$STAGE_DIR"

# 1. 打包自动更新 .zip（保留 macOS 签名与符号链接元数据）
ditto -c -k --keepParent "$ROOT_DIR/dist/PawHerd.app" "$ZIP_OUT"

# 2. 制作拖拽安装 .dmg（包含 PawHerd.app 与 Applications 快捷方式）
mkdir -p "$STAGE_DIR"
cp -R "$ROOT_DIR/dist/PawHerd.app" "$STAGE_DIR/PawHerd.app"
ln -s /Applications "$STAGE_DIR/Applications"
hdiutil create -volname "PawHerd" -srcfolder "$STAGE_DIR" -ov -format UDZO "$DMG_OUT" >/dev/null
rm -rf "$STAGE_DIR"

echo "✅ 发布包已生成:"
ls -lh "$DMG_OUT" "$ZIP_OUT"
echo "🔐 SHA-256 校验和:"
shasum -a 256 "$DMG_OUT" "$ZIP_OUT"
