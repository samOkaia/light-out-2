#!/usr/bin/env bash
# Pictures from the cloud: tools/shot.sh "<game args>" [WxH]. Software drawing, so no guide to speed.
cd "$(dirname "$0")/.."; mkdir -p review/tmp
xvfb-run -a -s "-screen 0 3200x1800x24" godot --path game --audio-driver Dummy --resolution "${2:-1512x860}" -- $1 2>&1 | grep -vE "^(Godot|Vulkan|OpenGL|$)|lavapipe|WARNING: .*VSync"
