#!/usr/bin/env bash
# Redraws Resources/AppIcon.icns from the robot in Sources/Barkley/Mascot.swift.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
iconset="$(mktemp -d)/AppIcon.iconset"
".build/release/Barkley" --export-iconset "$iconset"
iconutil -c icns "$iconset" -o Resources/AppIcon.icns
rm -rf "$(dirname "$iconset")"

echo "Wrote Resources/AppIcon.icns"
