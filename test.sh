#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
mkdir -p "$ROOT/.build"
xcrun swiftc -swift-version 5 -target "$(uname -m)-apple-macosx12.0" -parse-as-library \
  "$ROOT/Sources/ResizeEngine.swift" "$ROOT/Tests/ResizeEngineTests.swift" \
  -o "$ROOT/.build/ResizeEngineTests"
"$ROOT/.build/ResizeEngineTests"
