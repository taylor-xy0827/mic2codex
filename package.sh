#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

case "${1:-}" in
    "") ./build.sh ;;
    --existing) ;;
    *) echo "Usage: $0 [--existing]" >&2; exit 2 ;;
esac

app="$PWD/build/Mic2Codex.app"
codesign --verify --strict "$app"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
arch=$(uname -m)
dmg="$PWD/build/Mic2Codex-$version-$arch.dmg"
stage=$(mktemp -d "$PWD/build/dmg-stage.XXXXXX")
trap 'rm -rf "$stage"' EXIT

ditto "$app" "$stage/Mic2Codex.app"
ln -s /Applications "$stage/Applications"
hdiutil create -volname Mic2Codex -srcfolder "$stage" -fs HFS+ -format UDZO -ov "$dmg"
hdiutil verify "$dmg"
echo "$dmg"
