# Lights Out 2: starting brief

Paste this as the first message in the new project, and attach `game-director.skill`. Use that skill from the first step.

## What this is

A new build of my game Lights Out. The idea and story stay the same. The approach is new: a real game engine, real 3D models, and one small piece finished before anything else. Nothing from the first build's code is reused.

Start with **one street only**: Tinsel Row, a short market street with the Hotel Adequate, a few shop fronts, one alley, wet road, lamps and neon. One enemy type (the Clockman), the two limbs, one gun. About a minute of play. Finish it until I say "this is it". Only then do we go further.

## The rules

- **Nothing paid, ever.** No paid engines, stores, plugins, subscriptions or services.
- **You make every part yourself:** models, movement, textures, sound, music, code. I may hand you models or access to tools.
- **You are the director**, of the result and above all of the approach. Think first, tell me your choice and why, and tell me early if it turns out wrong.
- **Tools:** Godot as engine, Blender for models and movement, both free and driven by you through scripts.
- **Where:** build in the cloud, in a private GitHub repository. Judge speed and sharpness on my Mac (MacBook Pro, M1 Pro, 16 GB), where I play in a window of about 3024 x 1720 pixels. Aim at 55 frames per second or more. Ask before installing anything on my Mac.
- **Original game.** First person, two guns plus two supernatural limbs, light against dark. No names, characters, creatures, story or look from any existing game.
- Use helpers for parallel work once the first street is approved.
- Write to me in plain words, result first, with pictures. Label every before and after.

## The game

**Place:** Tallow Ward, a rain-soaked harbour district at night. The utility Noonday Light & Power has taken it over. Their floodlights burn all night, and people who sit in the dark on purpose disappear. Noonday wants to switch on the Zenith, a lamp inside St. Elmo's that makes night impossible.

**You:** Mara Quill, 41, a former Noonday lineworker. She climbed a pole to put the ward's power back on, and they switched the line on with her on it. She died on the pavement. Something in the dead wire got up with her.

**The Hush:** that something. The old quiet between lamps. Not evil, not kind: patient, hungry, curious. It whispers in short lower-case sentences ("you left one on.").

**The limbs:** two limbs from Mara's back, over each shoulder. Folded black paper or lacquered glass: hard facets, umbrella-rib joints, seams glowing ultramarine blue.
- Left, the **Clasp**: a three-fingered folding claw. Grabs, rips, throws.
- Right, the **Fan**: ribs that snap open into a black-glass blade. Slashes.
- They drink light. Light fills them and makes them glow; let it out as a blinding blast. Too full and they crack for a few seconds. In the dark they are quiet, reach further, and Mara heals. Light never switches them off.

**Wick:** her companion, a cat-sized broken street lantern on four bent wire legs, with two blue pinprick eyes. Vain, fussy, deadpan.

**Enemies, Noonday:** amber and white hi-vis over heavy charcoal coats, visors, a sun-disc emblem. The Clockman is the standard gunman. Later: Glazier (carries a harsh lamp), Bulwark (door-sized shield), Lineman (long hook), Foremen as bosses.

**Play:** you shoot and use the limbs at the same time. Break or drink lamps to make the dark yours. Grab an enemy (it does not die at once), throw it, slash, finish it. Dead enemies leave an Ember you can take for health. The resource is called Gloam.

## What I already decided on the first build

- **Look:** dark comic noir. Sharp surfaces, solid dark outlines, painted light and shadow. Blue night, not black: dark but always readable. Amber and white light belongs to the enemy, blue is mine. Not blurry, not arty.
- **Crispness comes first.** The world and the enemies must be as sharp as the gun and limbs, near and far, also while moving.
- **Enemies must be found at a glance,** without glowing outlines, icons above heads or anything that looks like a selection.
- **Close combat is the heart,** because that is where the limbs come in. Enemies must come to me.
- **Enemies need detail up close,** and a grabbed enemy must hang and move with weight, never glitchy.
- **Limbs move calmly and fluently** when idle; no flicker.
- **The world reacts:** small objects like tins move when shot or hit; things can be grabbed, thrown and broken.
- **Weight:** movement, recoil and physics should feel real, not floaty.
- **Stealth is possible:** small spread-out groups, hiding, clear warnings when I am seen.
- Keyboard and mouse, and a PlayStation controller. A full screen option. Goals always in view.
- No test may ever take over my mouse.

## First steps I expect

1. A short design note and your tool choice, in plain words.
2. Proof that the whole chain works: one test object from Blender into Godot into a build I can open.
3. The street, to final quality, with pictures along the way.
