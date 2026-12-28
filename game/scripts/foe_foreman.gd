class_name Foreman extends "res://scripts/foe_hands.gd"
## The boss of the street. Calm: walks, takes long aim, one hard shot; his cane turns the first slash from the front and answers it.
## Below half health he drops the calm: faster, two shots, three strokes. The claw takes him only then, or while he is stunned.
const AIMS := 1.35
const AIMS_HOT := .85
const SETTLES := .26                       # the barrel no longer follows you for this long before the shot
const SHOT := 22.0
const CANE := .62
const FLURRY := [.52, .90, 1.28]
const PARRY_EVERY := 3.6
const ANSWER := .62                        # from the parry to his stroke
var hot := false
var shot_in := 2.0
var parry_in := 0.0
var whistle_in := 1.6
var called := 0
var mark := Vector3.ZERO
var shots := 1
var sway := 0.0
var parried := -9.0
var stars: Array[MeshInstance3D] = []

func _kind() -> void:
	kind = "foreman"
	files = ["res://assets/cast/foreman.glb"]
	full = 360.0
	walk = 1.2
	press = 2.1
	run = 2.9
	near_you = 1.9
	near_wait = 5.5
	strike_at = 0.0
	shoots = false
	sees_dark = 6.5
	firm = .13
	flies = .9
	stays = .6
	weight = 1.15
	step_db = 2.0

func _dressed() -> void:
	hold("Pistol", "handR")
	hold("Cane", "handL")
	var t := body.tall
	for x in [-1.0, 1.0]:
		hold("ShoulderLamp", "chest", Transform3D(Basis.IDENTITY, Vector3(x * .20, 1.60 * t, -.01)), "Lamp%d" % int(x))
		var s := Kit.star(.36, "ffb045")
		thing("Lamp%d" % int(x)).add_child(s)
		s.position = Vector3(0, .03, -.12)
		stars.append(s)
	hold("Whistle", "chest", Transform3D(Basis.IDENTITY, Vector3(-.06, 1.38 * t, -.17)))
	glow(thing("Lamp1").get_parent(), sk.get_bone_global_rest(body.id.chest).affine_inverse() * Vector3(0, 1.72 * t, -.34), "ffb45a", 1.3, 5.0)

func drops() -> Array: return ["Pistol", "Cane"]
func _died(v: Vector3, how: String) -> void:
	super(v, how)
	for s in stars:
		if is_instance_valid(s): s.visible = false
func low() -> bool: return hp < full * .5

func _always(d: float) -> void:
	shot_in -= d
	parry_in -= d
	whistle_in -= d
	if state != S.ACT: aiming = 0
	if is_instance_valid(lights[0]):
		var want := 2.4 if hot else 1.3
		if state == S.ACT and doing == "rage": want = 5.0
		if state == S.ACT and doing == "aim": want += 2.2 * lens      # they flare up while he aims
		lights[0].light_energy = lerpf(lights[0].light_energy, want, 1 - exp(-6 * d))
		power[0] = lights[0].light_energy
		for s in stars:
			if is_instance_valid(s): s.scale = Vector3.ONE * clampf(.45 + lights[0].light_energy * .30, .5, 1.4)

func _fight(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	if low() and not hot:
		hot = true
		press = 3.5
		run = 4.8
		near_wait = 3.6
		start(S.ACT, "rage")
		Fx.play("alert", head_pos(), -3)
		return
	if knows and player.hp > 0:
		if whistle_in <= 0 and called < 2 and dist > 3.5 and thing("Whistle") and gone & 4 == 0:
			start(S.ACT, "whistle")
			return
		if clear and dist < 2.2 and game.may_press(self) and game.may_strike() and gone & 4 == 0:
			start(S.STRIKE, "flurry" if hot else "cane")
			Fx.play("notice", global_position, -8)
			return
		if clear and shot_in <= 0 and dist > 2.8 and dist < 24 and game.may_shoot(self) and thing("Pistol"):
			start(S.ACT, "aim")
			shots = 2 if hot else 1
			Fx.play("reload", middle(), -9)
			return
	super(d, to, dist, toward)

func _act(_d: float, to: Vector3, _dist: float, toward: Vector3) -> void:
	face = atan2(-to.x, -to.z)
	match doing:
		"aim":
			var long := AIMS_HOT if hot else AIMS
			if step > 0: long += .50 * step
			aiming = maxf(.01, long - st)
			lens = clampf(1 - aiming / AIMS, 0, 1)
			if st < long - SETTLES: mark = player.eye() + Vector3(0, -.35, 0)
			elif st - get_physics_process_delta_time() < long - SETTLES: Fx.play("dry", middle(), 0)      # the hammer: now move
			if st < .5 and not hot: mv = toward * .3
			if st > long:
				_bang()
				step += 1
				if step >= shots:
					shot_in = randf_range(2.0, 3.0) if hot else randf_range(3.0, 4.2)
					start(S.ACT, "lowers")
					aiming = 0
		"lowers": if st > .45: over(.3)
		"whistle":
			if step == 0 and st > .55:
				step = 1
				called += 1
				whistle_in = 24.0
				Fx.play("whistle", head_pos(), 3, .02)
				game.whistle(self)
				game.on_noise(global_position, 30)
			if st > 1.35: over(.3)
		"rage":
			if step == 0 and st > .5:
				step = 1
				thump(.25, 12)
				Fx.play("clang", global_position, -9)
				whistle_in = minf(whistle_in, 1.0) if called < 2 else whistle_in
			if st > 1.15:
				over(.2)
				shot_in = .4
		_: over()

func _muzzle() -> Vector3:
	var g := thing("Pistol")
	return g.global_transform * Vector3(0, .055, -.31) if g else muzzle

func _bang() -> void:
	var a := _muzzle()
	var sp := .008 if player.light > .2 else .03
	var from := middle()
	var to := (mark - a).normalized()
	to = (to + Vector3(randfn(0, sp), randfn(0, sp), randfn(0, sp))).normalized()
	var end := a + to * 40
	var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, end, 1 | 2 | 8))
	var man: Clockman = player.holding if player.holding is Clockman else null
	if h and h.collider == player and man and Geometry3D.get_closest_point_to_segment(man.middle(), a, h.position).distance_to(man.middle()) < .42:
		end = man.middle()
		man.hurt(55, to, end, "shield")
	elif h:
		end = h.position
		if h.collider == player:
			player.hurt(SHOT, global_position)
			player.velocity += to * Vector3(1, 0, 1) * 4
		else:
			Fx.burst(end, h.normal, 12, Color("ffca70"), 5, .8, .4)
			if h.collider is Prop: h.collider.shot(end, to, 1.6)
			else: Dress.shot(end, h.normal)
	Fx.tracer(a, end, false)
	Fx.light(a, Color("ffb050"), 9, 9)
	Fx.play("shot0", a, 0)
	Fx.play("eshot", a, -3)
	Fx.burst(a, to, 7, Color("ffe0a0"), 6, .9, .16)
	body.impulse(Vector3(3.2, -1.2, 0), Vector3(0, 0, .8))
	sway = 1.0
	game.on_noise(global_position, 17)

func _strike(_d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	var at: Array = {"cane": [CANE], "flurry": FLURRY, "answer": [ANSWER]}.get(doing, [CANE])
	var next: float = at[mini(step, at.size() - 1)]
	if step < at.size():
		if st < next - (.32 if step == 0 else .24): face = atan2(-to.x, -to.z)
		if dist > 1.5: mv = toward * (.75 if hot else .45)
		if st > next:
			step += 1
			game.struck = game.time
			Fx.play("slash", middle(), -6)
			if reaches(2.30, .80): hits(16.0 if doing == "cane" else 10.0 if doing == "flurry" else 14.0, 3.0)
	if st > at[-1] + (.85 if doing != "flurry" else 1.1):       # he has overreached: the moment for you
		over(.5)

## Is this blow coming from where he looks?
func _front() -> bool:
	return ((player.global_position - global_position) * Vector3(1, 0, 1)).normalized().dot(forward()) > .55

func _can_parry() -> bool:
	if parry_in > 0 or not thing("Cane") or gone & 4 or not _front(): return false
	return state < S.STRIKE and state >= S.FIGHT or state == S.ACT and doing in ["aim", "lowers"]

func _guard(dmg: float, dir: Vector3, at: Vector3, how: String) -> float:
	if how == "slash" and _can_parry():
		parry_in = PARRY_EVERY
		parried = game.time
		aiming = 0
		start(S.STRIKE, "answer")
		var c := middle() + forward() * .45 + UP * .15
		Fx.play("clang", c, 1)
		Fx.play("wood", c, -6)
		Fx.burst(c, forward(), 18, Color("ffd9a0"), 6, .6, .35)
		Fx.light(c, Color("ffc890"), 4, 4)
		player.limbs.shock(1, Vector3(.6, .3, 1.8))
		player.lean_v += Vector3(.06, 0, .10)
		velocity += dir * Vector3(1, 0, 1) * 1.5
		return 0
	return dmg

func hurt(dmg: float, dir: Vector3, at: Vector3, how: String) -> void:
	var aims := state == S.ACT
	super(dmg, dir, at, how)
	if aims and state == S.ACT and how in ["prop", "blast", "throw"]: stun(1.0)      # whatever is thrown at him spoils his aim

func gives_way(_m: String) -> bool: return game.time - parried > .1

func clasped(p: Player) -> bool:
	if state == S.STUN or low(): return true
	var c := p.limbs.tip[0] as Vector3
	Fx.play("clang", c, -2)
	Fx.burst(c, forward(), 12, Color("ffd9a0"), 5, .6, .35)
	p.limbs.shock(0, Vector3(-1.0, .3, 1.2))
	p.clasp_cd = .6
	p.did.clang += 1
	parried = game.time
	alert(false)
	if state == S.FIGHT: start(S.ACT, "beats")
	return false

func _upper(d: float, c: Dictionary) -> bool:
	airy = 0
	sway = maxf(0, sway - d * 3.2)
	var cane_down := Vector3(-.12, -1, -.18)
	var doc := game.time - parried
	if state == S.STUN: reeling(c, d)
	elif state == S.ACT and doing == "aim":        # side on, arm out straight: a duellist
		var v := (body.sk.global_basis.inverse() * (mark - bone_at("armR").origin)).normalized()
		var k := smoothstep(0, .35, st) if step == 0 else 1.0
		trunk(c, d, Vector3(.05, lerpf(-.2, .62, k), 0), Vector3(c.pit * .8, -.05, -.05), 11, .0)
		var sh := Vector3(.10, 1.50, -.16)
		right(Vector3(.26, 1.10, -.18).lerp(sh + v * .46 + Vector3(0, sway * .16, sway * .10), k), (Vector3(.1, -.6, -.8).lerp(v, k) + Vector3(0, sway * .9, 0)).normalized(), Vector3(0, 1, .1), 13, d)
		left(Vector3(-.30, 1.00, .16), Vector3(-.25, -1, .25), AHEAD, 9, d)
	elif state == S.ACT and doing == "whistle":
		var k := smoothstep(0, .38, st) * (1 - smoothstep(1.05, 1.3, st))
		trunk(c, d, Vector3(.10 * k, .1 * k, 0), Vector3(.16 * k, 0, 0), 10)
		right(Vector3(.30, 1.02, -.05).lerp(Vector3(.055, 1.60, -.20), k), Vector3(0, -1, -.2).lerp(Vector3(-.65, .75, .05), k), AHEAD, 11, d)
		left(Vector3(-.33, 1.02, -.12).lerp(Vector3(-.42, 1.92, -.10), k), cane_down.lerp(Vector3(-.15, 1, -.1), k), Vector3(0, .2, -1), 10, d)
	elif state == S.ACT and doing == "rage":
		var a := smoothstep(0, .35, st)
		var b := smoothstep(.45, .62, st)
		trunk(c, d, Vector3(-.45 * a + .72 * b, 0, 0), Vector3(-.3 * a + .5 * b, 0, 0), 14, .12 * a - .10 * b)
		both(Vector3(.16, 1.20, -.30).lerp(Vector3(.58, 1.36, .10), b), Vector3(-.3, -.6, -.6).lerp(Vector3(.8, -.3, .1), b), AHEAD, 16, d)
	elif state == S.STRIKE and doing in ["cane", "answer"]:
		var hit: float = CANE if doing == "cane" else ANSWER
		var par := 1 - smoothstep(.14, .30, st) if doing == "answer" else 0.0
		var a := smoothstep(.0, .34, st)
		var b := smoothstep(hit - .13, hit + .02, st)
		var e := smoothstep(hit + .25, hit + .75, st)
		trunk(c, d, Vector3(.10 * a - .34 * b + .2 * e, .72 * a - 1.40 * b + .7 * e, 0), Vector3(-.05, 0, 0), 22, .05, Vector3(0, 0, .04 * a - .12 * b + .08 * e))
		var hand := Vector3(-.36, 1.66, .10).lerp(Vector3(.10, 1.30, -.52), b).lerp(Vector3(-.32, 1.04, -.12), e).lerp(Vector3(-.10, 1.52, -.42), par)
		var dir := Vector3(-.35, .85, .55).lerp(Vector3(.75, -.10, -.65), b).lerp(cane_down, e).lerp(Vector3(.95, .30, -.05), par)
		left(Vector3(-.33, 1.02, -.12).lerp(hand, maxf(a, par)), cane_down.lerp(dir, maxf(a, par)), Vector3(0, .3, -1), 26, d)
		right(Vector3(.36, 1.05, .02), Vector3(.2, -1, -.1), AHEAD, 9, d)
	elif state == S.STRIKE and doing == "flurry":   # left to right, back again, and one from above
		var a := smoothstep(0, .32, st)
		var b := smoothstep(FLURRY[0] - .12, FLURRY[0], st)
		var b2 := smoothstep(FLURRY[1] - .14, FLURRY[1], st)
		var up := smoothstep(FLURRY[1] + .06, FLURRY[2] - .14, st)
		var b3 := smoothstep(FLURRY[2] - .12, FLURRY[2], st)
		var e := smoothstep(FLURRY[2] + .35, FLURRY[2] + .95, st)
		trunk(c, d, Vector3(-.15 - .10 * b2 + .35 * up - .75 * b3 + .4 * e, .70 * a - 1.35 * b + 1.35 * b2 - .6 * up, 0), Vector3(-.05, 0, 0), 24, .09, Vector3(0, 0, -.06 * b))
		var hand := Vector3(-.38, 1.60, .08).lerp(Vector3(.12, 1.32, -.50), b).lerp(Vector3(-.42, 1.30, -.40), b2).lerp(Vector3(-.24, 1.98, -.02), up).lerp(Vector3(-.14, 1.02, -.60), b3).lerp(Vector3(-.32, 1.04, -.12), e)
		var dir := Vector3(-.35, .8, .6).lerp(Vector3(.75, 0, -.65), b).lerp(Vector3(-.85, .05, -.5), b2).lerp(Vector3(.05, .8, .6), up).lerp(Vector3(.05, -.35, -.95), b3).lerp(cane_down, e)
		left(Vector3(-.33, 1.02, -.12).lerp(hand, a), cane_down.lerp(dir, a), Vector3(0, .3, -1), 28, d)
		right(Vector3(.40, 1.12, .06), Vector3(.3, -1, 0), AHEAD, 9, d)
	else:
		var f := state >= S.FIGHT
		var s: float = cos(c.w) * c.amp
		var ward := (1 - smoothstep(.2, .5, doc)) if doc < .5 else 0.0      # beats the claw aside
		# upright and unhurried; once the calm is gone he leans in like everyone else
		trunk(c, d, Vector3(-.26 if hot else .04, .10 * float(f) + ward * -.5, 0), gaze(c), 9, .04 if hot else -.02)
		right(Vector3(.30, 1.10 if f else 1.0, -.16 if f else .02 + s * .12), Vector3(.05, -.75, -.65) if f else Vector3(.1, -1, -.15), AHEAD if not f else Vector3(0, .6, -.8), 9, d)
		left(Vector3(-.33, 1.03 + maxf(0, -s) * .07, -.14 - s * .15).lerp(Vector3(-.02, 1.42, -.46), ward), (cane_down + Vector3(0, 0, -s * .35)).lerp(Vector3(.95, .3, -.1), ward), AHEAD, 9 + 14 * ward, d)
	return true
