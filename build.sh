#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="build/Mic2Codex.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/icons
swift Assets/GenerateIcons.swift build/icons
iconset="build/Mic2Codex.iconset"
mkdir -p "$iconset"
for size in 16 32 128 256 512; do
    cp "build/icons/icon-$size.png" "$iconset/icon_${size}x${size}.png"
    cp "build/icons/icon-$((size * 2)).png" "$iconset/icon_${size}x${size}@2x.png"
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/Mic2Codex.icns"
cp build/icons/MenuIcon*.png "$app/Contents/Resources/"
swiftc -swift-version 5 -O -target "$(uname -m)-apple-macos14.0" Sources/*.swift -o "$app/Contents/MacOS/Mic2Codex"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>io.github.taylor-xy0827.mic2codex</string>
<key>CFBundleName</key><string>Mic2Codex</string>
<key>CFBundleExecutable</key><string>Mic2Codex</string>
<key>CFBundleVersion</key><string>2</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>CFBundleShortVersionString</key><string>0.1.1</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>Mic2Codex</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
echo "$app"
