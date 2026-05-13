#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/dist/PhotoResize.app"
RELEASE_DIR="$ROOT/release"
ZIP="$RELEASE_DIR/PhotoResize.app.zip"

"$ROOT/build.sh"

rm -rf "$RELEASE_DIR"
mkdir -p "$RELEASE_DIR"

find "$APP" -print0 | xargs -0 xattr -d com.apple.FinderInfo 2>/dev/null || true
find "$APP" -print0 | xargs -0 xattr -d 'com.apple.ResourceFork' 2>/dev/null || true
find "$APP" -print0 | xargs -0 xattr -d 'com.apple.fileprovider.fpfs#P' 2>/dev/null || true
xattr -cr "$APP" 2>/dev/null || true
codesign --force --deep --sign - "$APP" >/dev/null
codesign --verify --deep --strict "$APP"

(
  cd "$ROOT/dist"
  COPYFILE_DISABLE=1 /usr/bin/zip -r -X "$ZIP" "PhotoResize.app" >/dev/null
)

echo "Created: $ZIP"
