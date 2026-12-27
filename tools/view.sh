#!/usr/bin/env bash
# tools/view.sh "name:x,y,z,yaw,pitch;..." [WxH]
cd "$(dirname "$0")/.."; mkdir -p review/tmp
xvfb-run -a -s "-screen 0 3200x1800x24" godot --path game --audio-driver Dummy --resolution "${2:-1512x860}" res://view.tscn -- "$1" 2>&1 | grep -E "ERROR|error|at:" | head -20
