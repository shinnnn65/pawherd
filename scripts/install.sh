#!/bin/zsh
# PawHerd 一键安装 / 升级脚本（自动下载最新 Release、安装至 /Applications、清除 Gatekeeper 隔离属性并启动）
set -euo pipefail

REPO="shinnnn65/pawherd"
APP_NAME="PawHerd.app"
INSTALL_PATH="/Applications/$APP_NAME"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

echo "🐾 正在查询 $REPO 最新版本..."
API_JSON=$(curl -fsSL "https://api.github.com/repos/$REPO/releases?per_page=5") || {
  echo "❌ 无法访问 GitHub Releases（若仓库当前为 Private，请直接在仓库 Releases 页面手动下载 .dmg）"
  exit 1
}

ZIP_URL=$(printf "%s" "$API_JSON" | /usr/bin/python3 -c '
import json, sys
releases = json.load(sys.stdin)
for r in releases:
    for a in r.get("assets", []):
        if a.get("name", "").endswith(".zip"):
            print(a["browser_download_url"])
            sys.exit(0)
sys.exit(1)
') || {
  echo "❌ 未在最新 Release 中找到安装包资源"
  exit 1
}

echo "⬇️  正在下载安装包..."
curl -fL "$ZIP_URL" -o "$TMP_DIR/PawHerd.zip"

echo "📦 正在安装到 /Applications..."
pkill -x PawHerd 2>/dev/null || true
ditto -x -k "$TMP_DIR/PawHerd.zip" "$TMP_DIR"
xattr -cr "$TMP_DIR/$APP_NAME" 2>/dev/null || true
rm -rf "$INSTALL_PATH"
mv "$TMP_DIR/$APP_NAME" "$INSTALL_PATH"

echo "🚀 启动 PawHerd..."
open "$INSTALL_PATH"
echo "✅ 安装完成！菜单栏已出现 🐾 图标。"
