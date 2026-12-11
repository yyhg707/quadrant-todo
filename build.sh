#!/bin/bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")" && pwd)"
APP="$ROOT/build/四象限待办.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
swiftc -O -parse-as-library "$ROOT/TaskStore.swift" "$ROOT/App.swift" -o "$APP/Contents/MacOS/QuadrantTodo" -framework SwiftUI -framework AppKit
cp "$ROOT/Info.plist" "$APP/Contents/Info.plist"
swift "$ROOT/Icon.swift" "$ROOT/build"
iconutil -c icns "$ROOT/build/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
printf 'Built: %s\n' "$APP"
