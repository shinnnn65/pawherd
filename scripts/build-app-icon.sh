#!/bin/zsh
# Build the native macOS .icns file from the PawHerd source artwork.
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
SOURCE="${1:-$ROOT_DIR/Sources/PawHerd/Resources/AppIconSource.png}"
OUTPUT="${2:?Usage: build-app-icon.sh <source.png> <output.icns>}"
ICONSET_DIR="$(mktemp -d)/PawHerd.iconset"
mkdir -p "$ICONSET_DIR"
trap 'python3 -c '\''import pathlib, shutil, sys; shutil.rmtree(pathlib.Path(sys.argv[1]).parent, ignore_errors=True)'\'' "${ICONSET_DIR:h}"' EXIT

for SIZE in 16 32 128 256 512; do
  sips -z "$SIZE" "$SIZE" "$SOURCE" --out "$ICONSET_DIR/icon_${SIZE}x${SIZE}.png" >/dev/null
  DOUBLE_SIZE=$((SIZE * 2))
  sips -z "$DOUBLE_SIZE" "$DOUBLE_SIZE" "$SOURCE" --out "$ICONSET_DIR/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
done

mkdir -p "${OUTPUT:h}"
iconutil -c icns "$ICONSET_DIR" -o "$OUTPUT"
