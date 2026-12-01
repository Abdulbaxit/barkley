#!/usr/bin/env bash
# Records the README's demo GIF from the real Touch Bar: starts Barkley in showcase mode, takes
# about ten screenshots of the Touch Bar a second, then turns them into docs/demo.gif.
# Usage: scripts/record-demo.sh [seconds]
set -euo pipefail
cd "$(dirname "$0")/.."

seconds="${1:-48}"
frames="$(mktemp -d)"
trap 'rm -rf "$frames"' EXIT

[ -d build/Barkley.app ] || scripts/build.sh release
pkill -f "Barkley.app/Contents/MacOS/Barkley" 2>/dev/null || true
sleep 1
open build/Barkley.app --args --showcase
sleep 2

end=$(( $(date +%s) + seconds ))
while [ "$(date +%s)" -lt "$end" ]; do
  stamp=$(python3 -c 'import time; print(int(time.time() * 1000))')
  screencapture -x -b "$frames/$stamp.png"
  sleep 0.04
done

# KEEP=<dir> keeps the screenshots, e.g. to pick stills for the README.
if [ -n "${KEEP:-}" ]; then mkdir -p "$KEEP" && cp "$frames"/*.png "$KEEP"/; fi

# Back to normal.
pkill -f "Barkley.app/Contents/MacOS/Barkley" 2>/dev/null || true
open build/Barkley.app

mkdir -p docs
# Keep the left part of the bar (Esc, Barkley and Claude), at half size.
swift scripts/make-gif.swift docs/demo.gif "${CROP:-1500}" "${SCALE:-0.5}" "$frames"
