# The limbs: study and design (28 December)

Owner: "The way that the limbs look and move, do a study on exoskeleton limbs and apply this to the design of the limbs." The limbs must read as a real machine that could be built and worn, in black lacquer and worn metal, with the Hush's ultramarine light inside. This replaces "folded paper" as the look. The Fan keeps its umbrella ribs and black-glass blades.

## What real machines teach

| Finding | Source | What we do with it |
|---|---|---|
| Wearable extra arms hang behind the shoulder on a harness; forces go to chest, hips, spine | MIT MantisBot thesis (Hahm 2019), MIT shoulder arms (IEEE Spectrum) | A yoke plate behind Mara; both limbs come from fixed shoulders just out of view |
| A shoulder is not a ball: scapula hinge, then three pin joints at right angles, 1st axis tilted 30 degrees, 3rd at 135 | Maryland MGA exoskeleton | A visible stack of turning housings (drum, fork, drum) at the shoulder |
| The elbow is one pin, 0 to 142 degrees, never backwards | MGA | A true hinge with a stop. Links are RIGID: they never stretch, curve or scale |
| Straight drives with a screw or piston lie along the link and push a crank beyond the joint; the rod comes out visibly | MantisBot | A cylinder with a polished rod across the elbow, truly following the angle |
| Heavy drives sit near the body; the hand is moved by cables in sheaths over pulleys | ULIX cable elbow, Bowden exosuits | Thick at the shoulder, slim at the hand. Two sheathed cables per limb that hang slack when the elbow bends |
| The forearm rolls in a ring bearing | ULIX | A ring bearing before the hand; the hand turns there |
| Links are U-shaped or box beams with cut-outs; pins with bronze bushings; carbon and aluminium at the end | MantisBot, ULIX | Open box beams you can look into, bolts, bronze rings, bare metal where parts rub |
| A worn arm swings on after a stop (about 1.5 Hz, little damping), because the harness gives. Unshaped stops feel unpleasant to the wearer | "Third arm" vibration study (arXiv 1808.03667) | One small, damped after-swing of the whole limb after a hard stop, never repeated wobble |
| Purposeful reaching has a bell-shaped speed curve; big joints start first, small ones follow | motor control literature (Todorov 1998, minimum jerk) | Joint speeds rise and fall smoothly: shoulder, elbow, wrist, fingers in that order |

Lifting is slow and strong, striking is stored energy: a latch lets go, so a slash is very fast and the return is slow.

## Reach

Rigid arms reach about 2 m. For more, the Clasp FIRES ITS HAND ON A CABLE: a winch drum on the forearm, twin cables, the claw flies, bites, the winch reels it in. Same reach numbers as before (6 m, 8.5 m in the dark). It must have clear line of sight.

## Parts (Blender: origin at the joint, pointing along +Y = forward (-Z) in Godot, top = +Z = up in Godot). All in assets/gear.glb

Shared by both limbs (mirroring by the code with a negative x scale is not allowed; build symmetrical or with an `R` version):
- `Yoke`: plate and shoulder bracket, origin at the shoulder point.
- `ShDrum`: first housing, turns round its up axis. `ShFork`: fork that carries the upper link, hinge axis = X through the origin.
- `Upper`: box beam, 0.86 long, from shoulder hinge to elbow hinge (axis X at both ends).
- `Fore`: slimmer beam, 0.80 long, from elbow hinge to wrist centre, with a crank arm behind/above the elbow.
- `Cyl`: drive cylinder, origin at its rear eye, pointing at the rod end, 0.40 long. `Rod`: polished rod 0.42 long, origin at its front eye, pointing BACK into the cylinder (so -Y).
  Eye points: on `Upper` at (0, 0.30, 0.085); on `Fore` at (0, 0.06, 0.105) measured from the elbow. Real bend 0 to 142 degrees must work without the rod leaving the cylinder: the modeller may move these points and reports the final numbers here.
  **FINAL numbers (modeller, 28 Dec; checked 0 to 142 degrees).** The drive is a triceps type: it lies on the OUTER side (+Z, up) in the open top of the beam and pushes a crank BEHIND the elbow pin.
  - Rear eye (origin of `Cyl`) on `Upper` at **(0, 0.30, 0.085)**. Front eye (origin of `Rod`) on `Fore` at **(0, -0.112, 0.038)** from the elbow. Godot axes: (0, 0.085, -0.30) and (0, 0.038, 0.112), the same as `EYE_U` and `EYE_F` in limbs.gd (the model was fitted to those, 09:12; an earlier note here said 0.105 and 0.104).
  - The elbow folds DOWN (towards -Z, away from the cylinder): in Godot `Fore.rotation.x = -bend`. Folding upwards would drive the rod through the beam. To make the elbow point elsewhere, roll the whole arm.
  - `Cyl` looks at the rod eye, `Rod` has the same direction and sits at the front eye. Smallest visible bend at rest: about 6 degrees looks natural (stop pad).
  - All of `Yoke`, `ShDrum`, `ShFork`, `Upper` share one origin: the shoulder point. Drum turns round up, `Upper` pitches in the fork.
  - Cable clamps for hanging hoses, x is + and -: `Upper` (±0.060, 0.24, 0.0) and (±0.060, 0.66, 0.0); `Fore` (±0.046, 0.20, -0.005) and (±0.042, 0.66, -0.005). `Pulley` on the elbow pin at (±0.066, 0, 0); a second one sits in the bracket on `Fore` at (0, 0.70, 0.055).
  - `Palm` and `FanHub` have their origin at the wrist centre, as before (fingers start 0.075 forward, 0.055 out). **The nine blades turn on the pin of `FanHub`, 0.055 in front of the wrist: Godot (0, 0.004*(i-4), -0.055)**, so the ribs come out clear of the ring bearing. `Winch` may be used on both limbs: the bearing blocks are on every `Fore`.
- `Ring`: ring bearing at the wrist, turns round the length axis. `Pulley`: small cable wheel, axis X.
- `HoseBit`: 0.05 long piece of sheathed cable, for a MultiMesh along a hanging curve. `CableBit`: 0.05 long piece of bare twin steel cable for the fired claw.
- Clasp: `Winch` (drum on the forearm, axis X, origin at its axle; sits on `Fore` at (0, 0.36, 0.07)), `Palm`, `Finger0`, `Finger1`, `Finger2` (lengths 0.20, 0.17, 0.19; three fingers, hinges with small rods).
- Fan: `FanHub`, `Blade` (0.84 long, nine of them).

## Moves

Keys: **Q** (or middle mouse, L1) = Clasp. **E** (or R1, V) = Fan. **Right mouse** (or Z, L2) = aim. Left mouse = shoot, F = blast.

Fan, E: the direction comes from what you do in that moment.
| You do | Move |
|---|---|
| nothing special | chain: right to left, left to right, then overhead down |
| flick the view, or strafe, left / right | cut in that direction |
| look flick up, or walk back | rising cut from below, throws a man up |
| look flick down, or run forward | overhead chop, splits what stands before you |
| crouch | low sweep at the legs, he falls |
| in the air | slam downward |
| hold E (0.3 s) and let go | long thrust with the closed Fan: pierces, pushes the man back |

With a man in the Clasp: **tap Q** throw, **E** tears: the Fan hooks in, both limbs pull with visible strain (about 0.9 s), he comes apart. Which part follows the same directions: nothing = in half at the waist, up = head, left/right = that arm, down/crouch = a leg (he lives on briefly without an arm or leg and can be torn again or thrown).

Limbs never pass through solid things: links are checked against the world, the elbow swings aside, a cut that meets a wall or car stops there with sparks and a mark and bounces back.

## Code contract (stubs exist; owners fill them in)

- `Gore.hit(at, dir, amount)` blood spray + stains. `Gore.cut(man, how, normal, dir)` with how = "waist", "head", "armL", "armR", "legL", "legR": separates the part, returns true if it happened. `Gore.strain(man, k)` k 0..1 while he is being pulled. `Gore.wet` 0..1: how bloody the limbs are.
- `Prop.cut(at, normal, dir)`: slices or breaks the thing along that plane. `Prop.wide`, `mass`, `take()`, `let_go()`, `held`, `hot` as before. All loose things are in `game.props`.
- `Lamp.drink_start()`, `Lamp.drink(k, claw)` every frame with k 0..1 and the claw's Transform3D, `Lamp.drink_stop()` if interrupted, `go_dark("drunk")` at the end.
- `Limbs.gulp(k)`: light running up the left limb to the back, 0..1.
- Fixed things (stalls, awnings, shop windows, car, hydrant, iron) are not in `game.props`. Called once per cut by the player: `Dress.slash(at, normal, dir, reach := 1.2) -> String` with `at` = where the blade is in the world. It cuts, breaks, sprays and marks by itself and says what it met: "" nothing, "iron", "cloth", "wood", "glass". `Dress.shot(at, normal)`: a bullet met the world there (breaks windows). `Dress.scar(at, normal, along, length, look)`: a lasting mark on any surface, look = "metal", "cloth", "stone", "hole", "dent".
- Loose things that stand still are world (layer 1) as well as prop (layer 2): test `collider is Prop` before you treat a hit as wall, and a ray to a prop may end on the prop itself. Heavy things may be thrown; Prop limits their speed by weight.
