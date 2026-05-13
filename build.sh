#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/dist/PhotoResize.app"
CONTENTS="$APP/Contents"
RESOURCES="$CONTENTS/Resources"

rm -rf "$APP"

osacompile -o "$APP" "$ROOT/Sources/PhotoResize.applescript"

mkdir -p "$RESOURCES"
cp "$ROOT/Sources/resize.sh" "$RESOURCES/resize.sh"
chmod +x "$RESOURCES/resize.sh"

set_or_add_string() {
  local key="$1"
  local value="$2"
  /usr/libexec/PlistBuddy -c "Set :$key $value" "$CONTENTS/Info.plist" 2>/dev/null || \
    /usr/libexec/PlistBuddy -c "Add :$key string $value" "$CONTENTS/Info.plist"
}

set_or_add_string "CFBundleIdentifier" "app.photoresize.PhotoResize"
set_or_add_string "CFBundleName" "PhotoResize"
set_or_add_string "CFBundleShortVersionString" "1.1"
set_or_add_string "CFBundleVersion" "2"
/usr/libexec/PlistBuddy -c "Delete :CFBundleDocumentTypes" "$CONTENTS/Info.plist" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes array" "$CONTENTS/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes:0 dict" "$CONTENTS/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes:0:CFBundleTypeName string Dropped Items" "$CONTENTS/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes:0:CFBundleTypeRole string Viewer" "$CONTENTS/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes array" "$CONTENTS/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes:0:LSItemContentTypes:0 string public.item" "$CONTENTS/Info.plist"
/usr/libexec/PlistBuddy -c "Add :CFBundleDocumentTypes:0:LSHandlerRank string Alternate" "$CONTENTS/Info.plist"
codesign --force --deep --sign - "$APP" >/dev/null

echo "Built: $APP"
