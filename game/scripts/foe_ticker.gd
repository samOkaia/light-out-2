class_name Ticker extends "res://scripts/foe_hands.gd"
## A clockwork runner. Circles you fast, comes in from the side, winds up audibly, leaps, cuts twice, springs away. Light as a toy:
## the claw throws him farthest, and the Fan halves him in the air.
const WINDS := .85                         # crouched, ticking faster and faster
const FLIES := .52                         # seconds in the air
const SHORT := 1.05                        # he lands this far in front of where you stood
const CUTS := [.20, .54]
const DAMAGE := 9.0
const GRAVITY := 18.0
var eye: MeshInstance3D                    # amber; it flares as the spring winds
var ticks: AudioStreamPlayer3D
var tick_t := 0.0
var turned := 0.0                          # of the key on his back
var key_at := Transform3D.IDENTITY
var leap_in := 1.0
var tried := 0.0
var aim_to := Vector3.ZERO
var way := Vector3.ZERO
var speed := 0.0
var tuck := 0.0

func _kind() -> void:
	kind = "ticker"
	files = ["res://assets/cast/ticker.glb"]
	full = 45.0
	walk = 1.5
	press = 4.3
	run = 6.0
	near_you = 4.6
	near_wait = 6.5
	strike_at = 0.0
	shoots = false
	girth = -.04
	flies = 1.45
	weight = .5
	step_db = -4.0
	quick = .80

func _dressed() -> void:
	_other_hip()
	hold("Blade", "handR", Transform3D.IDENTITY, "BladeR")
	hold("Blade", "handL", Transform3D.IDENTITY, "BladeL")
	var k := hold("Key", "chest", Transform3D(Basis.IDENTITY, Vector3(0, 1.33 * body.tall, .15)))
	key_at = k.transform
	eye = Kit.star(.34, "ffa030")
	var h := BoneAttachment3D.new()
	h.bone_name = "head"
	sk.add_child(h)
	h.add_child(eye)
	eye.position = sk.get_bone_global_rest(body.id.head).affine_inverse() * (sk.get_bone_global_rest(body.id.head).origin + Vector3(0, .09, -.16))
	glow(h, eye.position + Vector3(0, 0, -.1), "ffa030", .8, 2.6)
	ticks = voice("tick", -9, sk)

## His body is built of plates: parts.gd finds no closed edge at the left hip. It gets the right one, mirrored (once, for all Tickers).
func _other_hip() -> void:
	var rims: Dictionary = kit.get("rims", {})
	if rims.has("legL") or not rims.has("legR"): return
	var skin := meshes[0].skin
	var ids := {}
	for i in skin.get_bind_count():
		ids[String(skin.get_bind_name(i)) if skin.get_bind_name(i) != &"" else sk.get_bone_name(skin.get_bind_bone(i))] = i
	var swap := {}
	for n: String in ids:
		var o := n.left(-1) + ("L" if n.ends_with("R") else "R")
		swap[ids[n]] = ids.get(o, ids[n]) if n.right(1) in ["L", "R"] else ids[n]
	var m := Vector3(-1, 1, 1)
	var r: Dictionary = rims.legR.duplicate(true)
	r.o *= m
	r.B = Basis(-(r.B.x * m), r.B.y * m, r.B.z * m)
	for k in Parts.BINS:                         # the other way round
		var j := posmod(Parts.BINS / 2 - 1 - k, Parts.BINS)
		r.r[k] = rims.legR.r[j]
		r.y[k] = rims.legR.y[j]
	for i in r.pts.size(): r.pts[i] *= m
	for i in r.pb.size(): r.pb[i] = swap[r.pb[i]]
	for i in r.bones.size(): r.bones[i] = swap[r.bones[i]]
	rims["legL"] = r
	if not kit.get("caps", {}).has("legRA"): return
	var art: Node = load("res://assets/gore/gore.glb").instantiate()
	for side: String in ["A", "B"]:
		var src := art.find_child("Hip" + side, true, false) as MeshInstance3D
		kit.caps["legL" + side] = Parts._fit(src.mesh.surface_get_arrays(0), r, side == "B")
	art.free()

func drops() -> Array: return ["BladeR", "BladeL"]
func _died(v: Vector3, how: String) -> void:
	super(v, how)
	eye.visible = false
	Fx.play("dial", middle(), -6)
	Fx.burst(middle(), UP, 10, Color("d0a860"), 4, .7, .8)
func leaping() -> bool: return state == S.STRIKE and doing == "leap"
func parts_at(_m: String) -> String: return "waist" if leaping() or airy > .5 or doing == "cuts" and st < .12 else ""

func _always(d: float) -> void:
	leap_in -= d
	# you hear the spring: slow on his round, quick when he hunts, a rattle before the leap
	var wound := clampf(st / WINDS, 0, 1) if state == S.STRIKE and doing == "wind" else 0.0
	var gap := .52 if state < S.FIGHT else .20 if state != S.STRIKE else lerpf(.16, .042, wound)
	tick_t -= d
	if tick_t <= 0:
		tick_t = gap
		ticks.pitch_scale = 1.0 + wound * .55 + randf() * .03
		ticks.volume_db = -11 + wound * 11
		ticks.play()
	turned += d * (.8 if state < S.FIGHT else 3.0) * (1.0 - wound) - d * 26 * wound
	eye.scale = Vector3.ONE * (1.0 + wound * 1.3)
	lights[0].light_energy = .8 + wound * 2.4
	power[0] = lights[0].light_energy
	var k := thing("Key")
	if k: k.transform = key_at * Transform3D(Basis(Vector3.BACK, turned), Vector3.ZERO)

func _fight(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	if not knows or player.hp <= 0:
		super(d, to, dist, toward)
		return
	last = player.global_position
	lost = 0
	face = atan2(-to.x, -to.z)
	lens = .3
	var tok := game.may_press(self)
	var f := Basis(UP, player.yaw) * AHEAD
	tried = tried + d if tok and leap_in <= 0 else 0.0
	var side := f.angle_to(-toward) > .60       # not out of the middle of your view, unless it takes too long
	if tok and leap_in <= 0 and clear and dist > 2.9 and dist < 6.8 and (side or tried > 1.3) and game.may_strike():
		start(S.STRIKE, "wind")
		tried = 0
		velocity *= .3
		Fx.play("charge", middle(), -9)
		return
	# a place beside you, on the side he is already on
	var x := Vector3(f.z, 0, -f.x)
	if absf(toward.dot(x)) > .25: strafe = -signf(toward.dot(x))
	var goal := player.global_position + f.rotated(UP, -1.15 * strafe) * (near_you if tok and leap_in < .6 else near_wait)
	var v := goal - global_position
	v.y = 0
	if v.length() > .8:
		mv = _go(goal)
		top = press if v.length() < 2.5 else run
		if v.length() > 2.0 and dist > 3: face = atan2(-mv.x, -mv.z)
	else: mv = Vector3(toward.z, 0, -toward.x) * strafe * .35

func _strike(d: float, to: Vector3, _dist: float, toward: Vector3) -> void:
	match doing:
		"wind":
			lens = st / WINDS
			face = atan2(-to.x, -to.z)
			if st > WINDS:
				start(S.STRIKE, "leap")
				aim_to = player.global_position - toward * SHORT
				var v := (aim_to - global_position) * Vector3(1, 0, 1)
				way = v.normalized()
				speed = minf(v.length() / FLIES, 12)
				spring(way * speed + UP * GRAVITY * FLIES * .5)
				Fx.play("throw", global_position, -5)
				Fx.play("dial", global_position, -12)
		"leap":
			mv = way
			top = speed
			if st > .12 and is_on_floor() or st > 1.2:
				start(S.STRIKE, "cuts")
				_lands()
		"cuts":
			velocity = velocity.move_toward(Vector3(0, velocity.y, 0), 34 * d)
			if st < CUTS[1] - .12: face = atan2(-to.x, -to.z)
			if step < 2 and st > CUTS[step]:
				step += 1
				game.struck = game.time
				Fx.play("slash", middle(), -8, .15)
				if reaches(1.85, .45): hits(DAMAGE)
			if st > .92:
				start(S.STRIKE, "away")
				way = (-toward + Vector3(toward.z, 0, -toward.x) * strafe * .7).normalized()
				speed = 7.0
				spring(way * speed + UP * 3.6)
		"away":
			face = atan2(-to.x, -to.z)
			mv = way
			top = speed
			if st > .12 and is_on_floor() or st > .9:
				_lands()
				over()
				game.struck = game.time
				leap_in = randf_range(1.5, 2.6)

func _lands() -> void:
	stand()
	base.y = global_position.y
	Fx.play("step%d" % (randi() % 4), global_position, -5)

func _upper(d: float, c: Dictionary) -> bool:
	var a := 0.0
	if state == S.STRIKE and doing in ["leap", "away"]: a = 1.0
	elif state == S.STUN and not is_on_floor() and st < .8: a = 1.0
	tuck = move_toward(tuck, a, d * 9)
	airy = tuck
	if state == S.STUN: reeling(c, d)
	elif state == S.STRIKE and doing == "wind":
		var k := smoothstep(0, .30, st)
		var s := sin(st * 60) * .008 * st / WINDS        # the spring trembles
		trunk(c, d, Vector3(-.95 * k + s, s * 3, 0), Vector3(-.10, 0, s * 4), 14, .27 * k, Vector3(0, 0, .16 * k))
		both(Vector3(.40, 1.04, .34).lerp(Vector3(.46, 1.10, .36), k), Vector3(.35, .25, .9), UP, 14, d)
	elif state == S.STRIKE and doing == "leap":
		trunk(c, d, Vector3(-.52, 0, 0), Vector3(-.05, 0, 0), 18)
		both(Vector3(.40, 1.92, .02), Vector3(.25, .75, .5), Vector3(0, .6, -1), 16, d)
	elif state == S.STRIKE and doing == "cuts":
		var one := smoothstep(CUTS[0] - .11, CUTS[0] + .03, st)
		var two_ := smoothstep(CUTS[1] - .13, CUTS[1] + .03, st)
		var end := smoothstep(CUTS[1] + .1, .9, st)
		trunk(c, d, Vector3(-.34 - .16 * one + .2 * end, -.35 + .95 * one - 1.25 * two_ + .6 * end, 0), Vector3(-.05, 0, 0), 24, .12, Vector3(0, 0, -.05))
		right(Vector3(.42, 1.72, .02).lerp(Vector3(-.12, 1.12, -.50), one).lerp(Vector3(.42, 1.10, -.12), two_), Vector3(.3, .8, .4).lerp(Vector3(-.8, -.35, -.6), one).lerp(Vector3(.4, -.2, -1), two_), UP, 26, d)
		left(Vector3(-.42, 1.60, .10).lerp(Vector3(.14, 1.12, -.50), two_).lerp(Vector3(-.36, 1.05, -.15), end), Vector3(-.4, .7, .5).lerp(Vector3(.8, -.35, -.6), two_).lerp(Vector3(-.3, -.4, -1), end), UP, 26, d)
	elif state == S.STRIKE:
		trunk(c, d, Vector3(-.25, 0, 0), Vector3(-.1, 0, 0), 14)
		both(Vector3(.52, 1.28, -.18), Vector3(.7, -.1, -.7), UP, 14, d)
	elif state >= S.FIGHT:                       # bent low, blades trailing behind him as he runs
		trunk(c, d, Vector3(-.36 - .16 * c.run, 0, 0), Vector3(-.02, 0, 0), 11, .08)
		var s: float = cos(c.w) * c.amp * .10
		right(Vector3(.36, 1.02 + absf(s), .04 + .20 * c.run + s), Vector3(.25, -.45, 1.0 - 1.6 * (1 - c.run)), UP, 10, d)
		left(Vector3(-.36, 1.02 + absf(s), .04 + .20 * c.run - s), Vector3(-.25, -.45, 1.0 - 1.6 * (1 - c.run)), UP, 10, d)
	else:                                        # upright, jerky: the head moves in ticks
		var g := gaze(c)
		g.y = snappedf(g.y, .16)
		trunk(c, d, Vector3(-.10, 0, 0), g, 12)
		swinging(c, d, .33, .35, .8)
	if tuck > 0:                                 # knees drawn up, one before the other, then reaching for the ground
		var low := smoothstep(FLIES * .55, FLIES * .95, st) if doing == "leap" else .5
		foot_to(0, Vector3(-.13, .46, .14).lerp(Vector3(-.14, .12, -.30), low), lerpf(-.8, .25, low), tuck)
		foot_to(1, Vector3(.13, .30, .46).lerp(Vector3(.14, .16, .14), low), lerpf(-1.1, -.4, low), tuck)
	return true
