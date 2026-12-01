#!/usr/bin/env bash
# macOS + iCloud Documents workaround.
#
# When the project lives under ~/Documents, macOS attaches FinderInfo and
# file-provider xattrs to build products. codesign refuses to sign
# Flutter.framework when they are present. Keeping the build directory outside
# the protected folder avoids that.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CACHE="${SSHLINK_BUILD_CACHE:-$HOME/Library/Caches/SSHLinkBuild}"
mkdir -p "$CACHE"
if [ -L "$ROOT/build" ]; then
  echo "build already linked to $(readlink "$ROOT/build")"
  exit 0
fi
rm -rf "$ROOT/build"
ln -s "$CACHE" "$ROOT/build"
echo "build -> $CACHE"
