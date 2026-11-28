#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
SDK="$(xcrun --sdk macosx --show-sdk-path)"
BUILD="$ROOT/.build"
STAGING="$BUILD/PhotoResize.app"
APP="$ROOT/dist/PhotoResize.app"
SOURCES=("$ROOT"/Sources/*.swift)
ARCHS=(arm64 x86_64)

if [[ "${1:-}" == "--check" ]]; then
  for arch in "${ARCHS[@]}"; do
    xcrun swiftc -swift-version 5 -sdk "$SDK" -target "$arch-apple-macosx12.0" \
      -parse-as-library -typecheck "${SOURCES[@]}"
  done
  echo "Swift typecheck passed: arm64, x86_64 (macOS 12+)"
  exit 0
fi

if [[ "$#" -ne 0 ]]; then
  echo "Usage: ./build.sh [--check]" >&2
  exit 1
fi

mkdir -p "$BUILD"
for arch in "${ARCHS[@]}"; do
  xcrun swiftc -swift-version 5 -sdk "$SDK" -target "$arch-apple-macosx12.0" \
    -parse-as-library -O "${SOURCES[@]}" -o "$BUILD/PhotoResize-$arch"
done

rm -rf "$STAGING"
mkdir -p "$STAGING/Contents/MacOS" "$STAGING/Contents/Resources"
xcrun lipo -create "$BUILD/PhotoResize-arm64" "$BUILD/PhotoResize-x86_64" \
  -output "$STAGING/Contents/MacOS/PhotoResize"
cp "$ROOT/Info.plist" "$STAGING/Contents/Info.plist"
xcrun swift "$ROOT/scripts/make-icon.swift" "$BUILD/AppIcon.iconset"
xcrun iconutil -c icns "$BUILD/AppIcon.iconset" -o "$STAGING/Contents/Resources/AppIcon.icns"
/usr/bin/plutil -lint "$STAGING/Contents/Info.plist"
/usr/bin/codesign --force --sign - "$STAGING"
/usr/bin/codesign --verify --deep --strict "$STAGING"

mkdir -p "$ROOT/dist"
rm -rf "$APP"
mv "$STAGING" "$APP"
echo "Built universal macOS app: $APP"
