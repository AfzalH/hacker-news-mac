#!/bin/bash
set -eu
cd "$(dirname "$0")"
app="Hacker News.app"
mkdir -p "$app/Contents/"{MacOS,Resources}
swiftc -O -whole-module-optimization -target "$(uname -m)-apple-macos14.0" Sources/*.swift -o "$app/Contents/MacOS/HackerNews"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>HackerNews</string>
<key>CFBundleIdentifier</key><string>local.afzal.HackerNews</string>
<key>CFBundleName</key><string>Hacker News</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleIconFile</key><string>Icon</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir "$tmp/Icon.iconset"
swift Icon.swift "$tmp/Icon.iconset"
iconutil -c icns "$tmp/Icon.iconset" -o "$app/Contents/Resources/Icon.icns"
codesign --force --sign - "$app"
