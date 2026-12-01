#!/usr/bin/env bash
# Builds build/Barkley.app with the Command Line Tools alone; Xcode isn't needed.
# Usage: scripts/build.sh [release|debug]
set -euo pipefail
cd "$(dirname "$0")/.."

config="${1:-release}"
swift build -c "$config"

app="build/Barkley.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp ".build/$config/Barkley" "$app/Contents/MacOS/Barkley"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp Resources/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
# Sign with the local "Barkley Development" certificate when there is one (see
# scripts/make-dev-cert.sh), so macOS keeps Barkley's permissions across rebuilds.
if security find-certificate -c "Barkley Development" >/dev/null 2>&1 &&
   codesign --force --sign "Barkley Development" "$app" 2>/dev/null; then
  echo "Signed with Barkley Development"
else
  codesign --force --sign - "$app" >/dev/null
fi

echo "Built $app"
