# Eight enemies (round 4)

Owner, 28 December, after playable 3: "I like it!! ... we need more different enemies. Start with a total of 8." Eight kinds that LOOK and FIGHT differently, not outfits.

## Rules for every one
- Told apart in one second, at 20 m, at night, by **silhouette and gait** first, colour second. No glow outlines, no icons, no health bars.
- They all belong to **Noonday**: charcoal, amber, dirty white, the sun disc; amber or white light. Blue is the player's.
- Each asks a **different question** and has a **weakness the limbs answer**. The answer must be seen on the body.
- Every attack is **announced** by a pose or sound at least .4 s before it lands, and can be avoided by moving or answered with a limb.
- The pace of fighting stays "heavy and not too fast" (owner). Come to the player; close combat is the heart.
- Dying, tearing and blood work as for the Clockman (parts.gd, gore.gd, lean.gd). Nobody floats, pops or slides his feet.
- Original: names and designs are ours. Take nothing from existing games.

| Kind | Body (database) | Looks | Fights | Answer |
|---|---|---|---|---|
| **clockman** | as now | carbine, dial face | walks a round, bursts of three, butt stroke | anything |
| **glazier** | sorel-relay-of-glasshouse | dirty white hooded suit, a big square lamp in both hands on a chest strap, battery on the back | keeps 6 to 9 m away, turns the lamp on you: in his beam you are lit (no hiding, no healing) and the others shoot straighter. Lamp flares white after 1.2 s of steady aim: screen washes out for a moment. Weak in a fight, backs away | shoot, slash or hit the lamp (it bursts, he is stunned and nearly harmless), or grab him |
| **bulwark** | rhea-bracket | riot armour, a door-sized steel shield with a slit window and the sun disc, short club | walks at you behind the shield, always turned to you but **slowly**; shoves with it (knocks you back). Shield stops bullets, thrown light things and side slashes | the claw tears the **shield** off (it becomes a thing you hold and throw); low cut under it, thrown men or heavy things knock him over, or get behind him |
| **lineman** | ragnhild-solvang | amber bib overalls, hood, 2.6 m insulated pole with a hook | keeps 3 to 4.5 m, long sweeping poke; the hook catches you and pulls you 2 to 3 m towards the others | grab the pole just after he has reached out (it locks for .8 s: Q pulls him to you), cut the pole, or get inside its reach |
| **fuseman** | hendra-wijaya | thick blast suit, sealed hood with a glass port, belt of flares and charges | lobs burning charges (1.6 s fuse, bright, land with an amber ring of sparks); moves slowly; will not throw nearer than 4 m, kicks instead | the claw **catches or picks up the charge** and throws it back; a shot at his belt sets it off |
| **ticker** | obsidian-mecha-scout-unit7 | thin clockwork runner, one amber eye, wind-up key turning on the back, two short blades | sprints in from the side, leaps, slashes twice, springs away; winds up audibly (faster ticking) before each leap. Light: 45 health | it is light: the claw throws it farthest; a Fan cut during the leap halves it |
| **stoker** | viktor-draganov | huge boiler suit, grate glowing amber in the chest, steam from the shoulders, heavy steps you hear before you see him; scale 1.18 | walks through everything, does not stagger; overhead smash with both fists (cracks the street), then a charge of 8 m in a straight line that breaks furniture; 420 health | the claw does not lift him while he is whole (it slips off with a clang and he is pushed one step); lead the charge into a wall or lamp post: he is stunned and the boiler door hangs open: hit it, or tear it out |
| **foreman** | neeraj-dahiya | long amber shoulder lamps, peaked helmet, whistle, a heavy six-shot pistol and a cane; scale 1.08 | the boss of the street: calls men with the whistle (the reserve shift), makes all others bolder; calm walk, single hard shots with a long announced aim; parries the first front slash with the cane and strikes back; at half health throws off his coat of calm: faster, two shots, cane flurry. 360 health | grab only when he is stunned or below half; thrown things break his aim; slash from the side or after his strike |

## How it plugs in
`game.spawn(points, asleep, kind)` calls `Foes.make(kind)`, which loads `scripts/foe_<kind>.gd`, a class that `extends Clockman`. Read clockman.gd fully first; the block "for the other kinds to fill in" is the contract:
- `_kind()` numbers (health `full`, walk/press/run, near_you, strike_at, strike_damage, shoots, sees_dark, firm, girth, flies, stays, weight, step_db). `files` = models.
- `_dressed()` hang lights, sounds, extra parts. `_always(d)` each tick. `_fight(d, to, dist, toward)` and `_strike(...)` may be overridden (call `super` for the gunman's way). Own actions: `to_state(S.ACT)` with your own `doing := "leap"` variable, handled in `_act()`. Set `mv`, `face`, `top`; never move the body yourself except through `velocity`.
- `_upper(d, c)` poses arms, chest and head with `body.glide(name, target, speed, d)`: hand_r + gun_dir + gun_top (what the right hand holds points along gun_dir), hand_l + fing_l, `two` = 1 puts the left hand on the fore-end, 0 frees it. Return true when you did it all. Hips, legs and feet stay common unless you glide `hip`, `hip_rot`. **Targets are in a Clockman's measure**: `body.tall` scales them.
- `_guard(dmg, dir, at, how)` before damage. how: gun, head, slash, prop, throw, tear, blast ... `clasped(player)` when the claw arrives: return false when it does not take him (and do what happens instead: set `player.holding` to the shield Prop, pull him, clang). `_died(v, how)`.
- `game.may_press / may_shoot / may_strike` keep the fight readable: ask them before you attack.
- A held man is posed by `_hang()`; what he carries must behave there too.
- Things a dying man lets go (shield, pole, lamp) become a `Prop` or a simple RigidBody3D in `game.loose`.

## Models
`assets_src/make_foes.py` (new; import from make_cast.py) writes `game/assets/cast/<kind>.glb` + `_a.png` + `_n.png`. **Never in git.** Same skeleton and names as the crew. What he carries in the right hand is weighted to `handR`, in the left to `handL`, on the back/chest to `chest`. Parts that must come off or light up separately are extra meshes in their own file `game/assets/foe_gear.glb` (ours, may be in git), picked with `Mats.pick(load("res://assets/foe_gear.glb"), "Name")`: names `Shield, Pole, GlazierLamp, GlazierPack, Charge, Belt, Key, Blade, BoilerDoor, Pistol, Cane, Whistle, ShoulderLamp, Club`. In that file every hand-held part has its grip at the origin, long axis along -Z (Godot forward), top +Y; foe scripts hang them on a `BoneAttachment3D`.
