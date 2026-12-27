# Pipeline: the exact commands

- `tools/setup.sh`: installs Godot 4.7.2 and Blender 5.3.1 (as the `bpy` package) in a fresh cloud container.
- `tools/build.sh`: every asset from its script, import, then `build/LightsOut2.zip` with the Mac app.
- `tools/shot.sh "--shot"`: a picture through software drawing. Never a guide to speed.
- One asset: `/opt/bl/bin/python assets_src/make_lamp.py`, then `godot --headless --path game --import`.

Notes
- Material names in Blender decide the paint in the game (`game/scripts/mats.gd`).
- Each model carries a dark shell, material `outline`; the shader pushes it out.
- Instance uniforms of different shaders on one mesh share slots: always give each its own `instance_index`.
- The Mac app is signed "ad hoc" (no Apple account). macOS asks for one confirmation on first start.
- `unzip -l` on the zip shows `Lights Out 2.app`; the binary is universal.
