#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
official=false
publish=false
for option in "$@"; do
  case "$option" in
    --official) official=true ;;
    --publish) publish=true ;;
    *) echo "Usage: ./scripts/release.sh [--official] [--publish]" >&2; exit 2 ;;
  esac
done
content=../pawherd-content
if $official; then
  content_commit=$(git -C "$content" rev-parse HEAD)
fi
version=$(sed -n 's/^VERSION="\(.*\)"$/\1/p' scripts/build.sh)
build=$(sed -n 's/^BUILD_NUMBER="\([0-9]*\)"$/\1/p' scripts/build.sh)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ && -n "$build" ]]
commit=$(git rev-parse HEAD)
repo=shinnnn65/pawherd
check_source() {
  if $official; then
    if [[ -n $(git -C "$content" status --porcelain) || $(git -C "$content" rev-parse HEAD) != "$content_commit" || $(git -C "$content" ls-remote origin refs/heads/main | cut -f1) != "$content_commit" ]]; then
      echo "Publish with a clean content checkout matching origin/main." >&2
      exit 1
    fi
  fi
  if [[ -n $(git status --porcelain) || $(git rev-parse HEAD) != "$commit" || $(git ls-remote origin refs/heads/main | cut -f1) != "$commit" ]]; then
    echo 'Publish from a clean checkout of origin/main.' >&2
    exit 1
  fi
}
if $publish; then
  check_source
  latest=$(gh api "repos/$repo/releases/latest" --jq .tag_name)
  git fetch origin "refs/tags/$latest:refs/tags/$latest"
  previous_build=$(git show "$latest:scripts/build.sh" | sed -n 's/^BUILD_NUMBER="\([0-9]*\)"$/\1/p')
  python3 - "$version" "${latest#v}" "$build" "$previous_build" <<'PY'
import sys
version, previous, build, old_build = sys.argv[1:]
if tuple(map(int, version.split('.'))) <= tuple(map(int, previous.split('.'))) or int(build) <= int(old_build):
    sys.exit('Increase VERSION and BUILD_NUMBER together')
PY
fi
for file in README.md README.en.md; do
  grep -Fq "MIT · $version</p>" "$file"
done
grep -Fq "?? \"$version\"" Sources/PawHerd/App/Updater.swift
if grep -rnE '(/Users/|/home/)[A-Za-z0-9._-]+' Sources Tests scripts docs AGENTS.md CHANGE.md README*.md .github; then
  exit 1
else
  test "$?" = 1
fi
if $official; then
  python3 scripts/official.py release
else
  swift test
  ./scripts/package-release.sh
fi
dist/PawHerd.app/Contents/MacOS/PawHerd --bench
dmg="dist/PawHerd-$version-macos.dmg"
hdiutil verify "$dmg"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

awk -v heading="[$version]" '/^## / { if (seen++) exit; if ($2 != heading) exit 1 } seen { print }' CHANGE.md > "$work/notes.md"
ditto -xk dist/PawHerd-macos.zip "$work/unpacked"
app="$work/unpacked/PawHerd.app"
codesign --verify --deep --strict "$app"
lipo "$app/Contents/MacOS/PawHerd" -verify_arch arm64
test "$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist")" = "$version"
test "$(plutil -extract CFBundleVersion raw "$app/Contents/Info.plist")" = "$build"
python3 - "$version" "$work/notes.md" <<'PY'
import hashlib, json, sys
from pathlib import Path
notes = Path(sys.argv[2]).read_text().partition('\n')[2].strip()
digest = hashlib.sha256(Path('dist/PawHerd-macos.zip').read_bytes()).hexdigest()
manifest = json.loads(Path('dist/latest.json').read_text())
if not notes or manifest != dict(tag='v' + sys.argv[1], notes=notes, sha256=digest):
    sys.exit('Check CHANGE.md and dist/latest.json')
PY
echo "Verified PawHerd $version ($build)"
if $publish; then
  check_source
  gh release create "v$version" --repo "$repo" --target "$commit" --title "PawHerd $version" \
    --notes-file "$work/notes.md" "$dmg" dist/PawHerd-macos.zip dist/latest.json
fi
