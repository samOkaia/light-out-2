#!/usr/bin/env bash
# One command: every asset from nothing, then the game, then the Mac app.
set -euo pipefail
cd "$(dirname "$0")/.."
for s in assets_src/make_*.py; do echo "== $s"; /opt/bl/bin/python "$s" 2>&1 | grep -vE '^(INFO|Info|[0-9:]+ \| INFO)' || true; done
godot --headless --path game --import 2>&1 | grep -E "ERROR|SCRIPT" || true
mkdir -p build; rm -f build/LightsOut2.zip
godot --headless --path game --export-release "macOS" ../build/LightsOut2.zip 2>&1 | grep -E "ERROR|WARN" || true
ls -la build/LightsOut2.zip
