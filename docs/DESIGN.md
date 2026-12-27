# Lights Out 2: design note

**Fantasy.** You are Mara Quill, a dead lineworker who got up with something old and quiet folded into her back. You put out the lamps, and the dark becomes your hands.

**The three things that make it worth playing** (every round is tested against these)
1. **Close combat with the limbs.** You shoot with your own hands while the Clasp grabs and throws and the Fan slashes. The Clockman must come to you.
2. **Light is the terrain.** Amber and white is theirs, blue is yours. Breaking or drinking a lamp changes the fight.
3. **A street that is sharp and reacts.** Solid outlines, painted shadow, and things that fall over with weight.

**The first piece: Tinsel Row.** About 60 m of wet market street: Hotel Adequate, a few shop fronts, one alley, lamps, neon. One enemy (the Clockman), both limbs, one gun, about a minute of play. Goal on screen: put out the lamps on Tinsel Row and reach the hotel door.

**Machine.** MacBook Pro M1 Pro, 16 GB, window about 3024 x 1720. Target 55 frames per second or more, so at most 18 ms a frame. I aim for 12 ms, because the full game will be heavier. Mouse and keyboard, and a PlayStation controller.

## Tools, and why

- **Godot 4.7.2 (engine).** Free, no royalties. Shadows, edge smoothing, physics, path finding and sound are built in, and everything is text I can write by script. 4.8 came out this month; I take 4.7.2 because it has had two repair releases.
- **Blender 5.3.1 (models and movement).** Free, driven by Python scripts, one script per object.
- **Python with numpy (sound, textures).**
- **Not chosen:** the browser. It would give a link to click, but I would have to write lighting, physics and sharpness myself again, which is what cost the first build its rounds. The price we pay: you open an app instead of a link.

## How the look is made

- **Drawn at the window's real resolution** with 4x edge smoothing (MSAA). No tricks that build the picture over several frames, because those are what blur in motion.
- **Outlines are real geometry**, a dark shell around each model, so they get the same edge smoothing, and stay solid while moving. An outline filter over the finished picture was the alternative; it shimmers.
- **Light falls in hard steps**, like ink and flat paint, not in soft gradients. Shadow is deep blue, never black.
- **Enemies are found by light shapes, not markers:** a pale visor and hi-vis bands high on a dark coat, against a street kept calm and blue.

## What I can make well, and what will be weaker

- Strong: buildings, props, machines, coats, visors, the limbs, wet road, light.
- Harder: human movement made by script. I combine posed clips with engine physics and check it frame by frame. Expect this to need the most rounds.
- No lifelike faces. Noonday wears visors; that is style and also honesty.
- I cannot hear. I measure sound for level and clipping; you judge whether it is good.
- I cannot measure real speed in the cloud. Speed is only true on your Mac.

## Out of scope for now

Other enemies, the second gun, Wick as a full companion, story scenes, missions, the rest of Tallow Ward.
