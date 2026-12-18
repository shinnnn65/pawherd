#!/bin/zsh
# 生成用于发布到 GitHub Releases 的安装包与更新清单：
# 1. dist/PawHerd-<version>-macos.dmg （带 Applications 拖拽快捷方式的安装镜像）
# 2. dist/PawHerd-macos.zip           （供应用内一键自动热更新下载替换）
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

notarize=false
case "$*" in
  "") ;;
  --notarize) notarize=true ;;
  *) echo "Usage: ./scripts/package-release.sh [--notarize]" >&2; exit 2 ;;
esac

notarize_and_staple() {
  xcrun notarytool submit "$1" --keychain-profile "${PAWHERD_NOTARY_PROFILE:-Apple-Notary}" --wait
  xcrun stapler staple "$2"
  xcrun stapler validate "$2"
}

BUILD_CONFIG=release "$ROOT_DIR/scripts/build.sh"

VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$ROOT_DIR/dist/PawHerd.app/Contents/Info.plist")
ZIP_OUT="$ROOT_DIR/dist/PawHerd-macos.zip"
DMG_OUT="$ROOT_DIR/dist/PawHerd-${VERSION}-macos.dmg"
STAGE_DIR="$ROOT_DIR/dist/dmg-stage"

rm -f "$ZIP_OUT" "$DMG_OUT" dist/latest.json
rm -rf "$STAGE_DIR"

if $notarize; then
  identity="${PAWHERD_SIGN_IDENTITY:-Developer ID Application:}"
  app="$ROOT_DIR/dist/PawHerd.app"
  codesign --force --timestamp --options runtime --sign "$identity" "$app"
  codesign --verify --strict --deep "$app"
  work=$(mktemp -d)
  trap 'rm -rf "$work"' EXIT
  ditto -c -k --keepParent "$app" "$work/PawHerd.zip"
  notarize_and_staple "$work/PawHerd.zip" "$app"
  spctl --assess --type execute "$app"
fi

# 1. 打包自动更新 .zip（保留 macOS 签名与符号链接元数据）
ditto -c -k --keepParent "$ROOT_DIR/dist/PawHerd.app" "$ZIP_OUT"

# 2. 制作拖拽安装 .dmg（包含 PawHerd.app 与 Applications 快捷方式）
mkdir -p "$STAGE_DIR"
cp -R "$ROOT_DIR/dist/PawHerd.app" "$STAGE_DIR/PawHerd.app"
ln -s /Applications "$STAGE_DIR/Applications"
hdiutil create -volname "PawHerd" -srcfolder "$STAGE_DIR" -ov -format UDZO "$DMG_OUT" >/dev/null
rm -rf "$STAGE_DIR"

if $notarize; then
  codesign --timestamp --sign "$identity" "$DMG_OUT"
  notarize_and_staple "$DMG_OUT" "$DMG_OUT"
  codesign --verify --strict "$DMG_OUT"
  spctl --assess --type open --context context:primary-signature "$DMG_OUT"
fi

# Bind the manifest to the exact ZIP uploaded alongside it.
python3 - "$VERSION" <<'PYTHON'
import hashlib
import json
import sys
from pathlib import Path

version = sys.argv[1]
notes = Path('CHANGE.md').read_text().partition(f'## [{version}]')[2].partition('\n## ')[0]
manifest = {
    'tag': f'v{version}',
    'notes': notes.partition('\n')[2].strip(),
    'sha256': hashlib.sha256(Path('dist/PawHerd-macos.zip').read_bytes()).hexdigest(),
}
Path('dist/latest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + '\n')
PYTHON

echo "✅ 发布包已生成:"
ls -lh "$DMG_OUT" "$ZIP_OUT" dist/latest.json
echo "🔐 SHA-256 校验和:"
shasum -a 256 "$DMG_OUT" "$ZIP_OUT"
