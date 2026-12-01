#!/usr/bin/env bash
# Builds the download for GitHub Releases: a universal Barkley.app (Apple silicon and Intel) in
# dist/Barkley-<version>.zip, and prints the SHA-256 the Homebrew cask needs.
# Usage: scripts/release.sh
set -euo pipefail
cd "$(dirname "$0")/.."

version=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" Resources/Info.plist)
for arch in arm64 x86_64; do
  swift build -c release --triple "$arch-apple-macosx12.0"
done

app="dist/Barkley.app"
rm -rf dist
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
lipo -create -output "$app/Contents/MacOS/Barkley" \
  .build/arm64-apple-macosx/release/Barkley .build/x86_64-apple-macosx/release/Barkley
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
# Ad hoc: Barkley isn't notarized (that needs a paid Apple developer account), so the first
# launch needs System Settings → Privacy & Security → Open Anyway. See the README.
codesign --force --sign - "$app"

zip="dist/Barkley-$version.zip"
ditto -c -k --keepParent "$app" "$zip"
lipo -archs "$app/Contents/MacOS/Barkley"
echo "Built $zip"
shasum -a 256 "$zip"
