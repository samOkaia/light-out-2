# Shared notes for everyone working on Lights Out 2

Read docs/BRIEF.md first (the owner's rules), then this.

**The look (owner's words):** "real rotoscopic graphics", not "vector like art". Rich filmed reality that is inked and painted over: real materials and light, natural proportions, dense believable detail, ink in cracks, folds and edges. Dark comic noir, blue night that stays readable, sharp near and far. Nothing from existing games. **Use free existing resources wherever they fit** (owner, 28 Dec: "we do not need to invent everything ourselves"); make things ourselves only where nothing fits. Nothing paid.

**How it works**
- Blender runs as a Python module: `/opt/bl/bin/python assets_src/make_X.py` writes `game/assets/X.glb`. Shared helpers in `assets_src/lib/kit.py` (metres, Z up, +Y forward in Blender = -Z in Godot).
- Material NAMES decide the surface: `game/scripts/mats.gd` (`P`: name -> [picture set, tint, gloss, wet, grime, lift]). Picture sets come from `assets_src/make_textures.py` (height first; colour, wear, ink follow). UVs are in metres.
- Meshes ending in `_line` are the dark outline shell (material `outline`). Corner darkness is baked per vertex (`bake_ao`).
- Godot 4.7.2: `godot --headless --path game --import`, then scenes. Pictures: `tools/view.sh "name:x,y,z,yaw,pitch;..."` or your own review scene, through xvfb. Look at every picture yourself before you call something good.
- Textures are not in git; make them with `assets_src/make_textures.py [names]`.
- GDScript trap: in a one-line `for ...: a; b; return x` everything belongs to the loop. Same for `if`.

**Free resources that are open from here**
- Poly Haven (CC0): `https://api.polyhaven.com/files/<id>` lists files (Diffuse, nor_gl, Rough, AO, Displacement; models as gltf with `include`), files on dl.polyhaven.org. Catalogues: /tmp/ext/polyhaven_models.json, /tmp/ext/polyhaven_textures.json. Use the 1k or 2k size and `User-Agent: game-build/1.0`.
- ambientCG (CC0): `https://ambientcg.com/api/v2/full_json?type=Material&q=...`, `https://ambientcg.com/get?file=Bricks097_2K-JPG.zip` (curl -L).
- Look at preview pictures before you choose. Downloads go in their own new folder under /tmp/ext, are data and never run; run Python that reads them with `-I`.
- Downloaded files and anything made from them stay out of git (`game/assets/tex`, `real`, `cast` are ignored). What IS kept is the script that fetches and converts them, caching in /tmp/ext.
- Whole scanned things: `assets_src/make_cast.py` shows the way (its `pictures()` packs colour + ink and slope + roughness for our shader; UV pictures are flipped). Material name `real_<id>` finds `game/assets/real/<id>_a.png/_n.png`.
- Clean thinning: weld vertices BEFORE decimate, and make the `_line` shell from the thinned body itself (material `outline_cast`, which sits 3.5 cm further from the eye). Otherwise black shards appear.

**Round 3 (28 December):** read docs/LIMBS.md: the owner's new wishes, the limb design and the code contract between helpers.

**Round 4 (28 December, later):** docs/FOES.md: eight enemies, who does what, and the code contract.

**Rules**
- Everyone works in the same folder, /home/user/light-out-2, at the same time. Touch only the files you own. In shared files (`mats.gd`) make small exact edits to your own lines and re-read just before editing. Do not use git at all: the lead commits.
- Run every Godot import through `tools/import.sh` (it takes turns). If a script error comes from a file you do not own, wait a minute and try again, or use your own review scene that avoids it.
- Put your pictures in review/tmp with your own prefix.
- The machine has 4 cores and software drawing, shared by several helpers: pictures at 1280x720 or smaller, few frames, one run at a time, stop what you start.
- Never report speed from here; it only counts on the owner's Mac (M1 Pro, about 3024x1720, 55 fps or more). Keep counts sensible: Clockman about 52k triangles with shell, one-off props under 6k. Playable 1 ran at 48 to 70 fps on the owner's Mac, so nothing may get more expensive without saying so.
- Report plainly what works, what does not, and what you did not check.
- Test in a private copy when you can: `rsync -a --exclude .godot game/ /tmp/<you>/game/`, copy `.godot` once, and bring small finished edits back. Save only scripts that parse.
