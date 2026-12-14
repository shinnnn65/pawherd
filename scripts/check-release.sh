#!/bin/bash
# Compare the complete push with its base, including multi-commit merges.
set -euo pipefail
base=$1
version=$(sed -n 's/^VERSION="\(.*\)"$/\1/p' scripts/build.sh)
build=$(sed -n 's/^BUILD_NUMBER="\([0-9]*\)"$/\1/p' scripts/build.sh)
previous=$(git show "$base:scripts/build.sh")
old_version=$(sed -n 's/^VERSION="\(.*\)"$/\1/p' <<< "$previous")
old_build=$(sed -n 's/^BUILD_NUMBER="\([0-9]*\)"$/\1/p' <<< "$previous")
if [[ "$version" == "$old_version" && "$GITHUB_EVENT_NAME" != workflow_dispatch ]]; then
  # A workflow fix can explicitly retry a failed version bump on the next push.
  retry=$(git log -1 --format='%(trailers:key=Retry-Release,valueonly)')
  if [[ "$retry" != "v$version" ]]; then
    echo 'Version unchanged. Skipping release.'
    exit 0
  fi
  previous=$(git show "$base^:scripts/build.sh")
  old_version=$(sed -n 's/^VERSION="\(.*\)"$/\1/p' <<< "$previous")
  old_build=$(sed -n 's/^BUILD_NUMBER="\([0-9]*\)"$/\1/p' <<< "$previous")
fi
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo 'Expected a stable version'; exit 1; }
if [[ "$GITHUB_EVENT_NAME" != workflow_dispatch ]]; then
  python3 - "$version" "$old_version" "$build" "$old_build" <<'PY'
import sys
version, previous, build, old_build = sys.argv[1:]
if tuple(map(int, version.split('.'))) <= tuple(map(int, previous.split('-', 1)[0].split('.'))) or int(build) <= int(old_build):
    sys.exit('Increase VERSION and BUILD_NUMBER together')
PY
fi
for file in README.md README.en.md; do
  grep -Fq "MIT · $version</p>" "$file"
done
grep -Fq "?? \"$version\"" Sources/PawHerd/App/Updater.swift
awk -v heading="[$version]" '/^## / { if (seen++) exit; if ($2 != heading) exit 1 } seen { print }' CHANGE.md > "$RUNNER_TEMP/release-notes.md"
grep -q '[^[:space:]]' < <(tail -n +2 "$RUNNER_TEMP/release-notes.md")
echo "version=$version" >> "$GITHUB_OUTPUT"
