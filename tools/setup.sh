#!/usr/bin/env bash
# Installs the free tools in a fresh cloud container. Pinned versions.
set -euo pipefail
ROOT=$(cd "$(dirname "$0")/.." && pwd)
GV=4.7.2-stable; TV=4.7.2.stable
apt-get update -qq && apt-get install -y -qq mesa-vulkan-drivers vulkan-tools xvfb ffmpeg unzip >/dev/null
[ -x /opt/bl/bin/python ] || python3.13 -m venv /opt/bl
/opt/bl/bin/pip -q install bpy==5.3.1 pillow scipy
if ! command -v godot >/dev/null; then
  mkdir -p /opt/godot; cd /opt/godot
  B=https://github.com/godotengine/godot/releases/download/$GV
  for f in Godot_v${GV}_linux.x86_64.zip Godot_v${GV}_export_templates.tpz SHA512-SUMS.txt; do curl -fsSL -O $B/$f & done; wait
  sha512sum -c SHA512-SUMS.txt --ignore-missing
  unzip -qo Godot_v${GV}_linux.x86_64.zip
  ln -sf /opt/godot/Godot_v${GV}_linux.x86_64 /usr/local/bin/godot
  D=~/.local/share/godot/export_templates/$TV; mkdir -p "$D"
  unzip -qoj Godot_v${GV}_export_templates.tpz templates/macos.zip templates/version.txt -d "$D"
fi
# The surfaces, scanned props and characters are not in git: fetch and convert them (free downloads)
cd "$ROOT"; for s in textures real cast foes foe_gear; do /opt/bl/bin/python assets_src/make_$s.py; done
godot --version
