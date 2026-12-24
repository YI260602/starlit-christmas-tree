#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="dist/星雪之树.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/index.html "$APP/Contents/Resources/index.html"
cp LICENSE.md "$APP/Contents/Resources/LICENSE.md"
cp THIRD-PARTY-NOTICES.md "$APP/Contents/Resources/THIRD-PARTY-NOTICES.md"
xcrun swiftc -module-cache-path "$PWD/dist/module-cache" -O -target "$(uname -m)-apple-macos12.0" -framework AppKit -framework WebKit -framework CoreGraphics Sources/main.swift -o "$APP/Contents/MacOS/StarlitWallpaper"
codesign --force --sign - "$APP"
echo "$PWD/$APP"
