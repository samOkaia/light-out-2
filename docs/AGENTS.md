# Shared notes for everyone working on Lights Out 2

Read docs/BRIEF.md first (the owner's rules), then this.

**The look (owner's words):** "real rotoscopic graphics", not "vector like art". Rich filmed reality that is inked and painted over: real materials and light, natural proportions, dense believable detail, ink in cracks, folds and edges. Dark comic noir, blue night that stays readable, sharp near and far. Nothing from existing games. Everything made by us from scripts; no downloads of models, textures, sounds.

**How it works**
- Blender runs as a Python module: `/opt/bl/bin/python assets_src/make_X.py` writes `game/assets/X.glb`. Shared helpers in `assets_src/lib/kit.py` (metres, Z up, +Y forward in Blender = -Z in Godot).
- Material NAMES decide the surface: `game/scripts/mats.gd` (`P`: name -> [picture set, tint, gloss, wet, grime, lift]). Picture sets come from `assets_src/make_textures.py` (height first; colour, wear, ink follow). UVs are in metres.
- Meshes ending in `_line` are the dark outline shell (material `outline`). Corner darkness is baked per vertex (`bake_ao`).
- Godot 4.7.2: `godot --headless --path game --import`, then scenes. Pictures: `tools/view.sh "name:x,y,z,yaw,pitch;..."` or your own review scene, through xvfb. Look at every picture yourself before you call something good.
- Textures are not in git; make them with `assets_src/make_textures.py [names]`.
- GDScript trap: in a one-line `for ...: a; b; return x` everything belongs to the loop. Same for `if`.

**Rules**
- Everyone works in the same folder, /home/user/light-out-2, at the same time. Touch only the files you own. In shared files (`mats.gd`) make small exact edits to your own lines and re-read just before editing. Do not use git at all: the lead commits.
- Run every Godot import through `tools/import.sh` (it takes turns). If a script error comes from a file you do not own, wait a minute and try again, or use your own review scene that avoids it.
- Put your pictures in review/tmp with your own prefix.
- The machine has 4 cores and software drawing, shared by several helpers: pictures at 1280x720 or smaller, few frames, one run at a time, stop what you start.
- Never report speed from here; it only counts on the owner's Mac (M1 Pro, about 3024x1720, 55 fps or more). Keep counts sensible: Clockman under 45k triangles with shell, one-off props under 6k.
- Report plainly what works, what does not, and what you did not check.
