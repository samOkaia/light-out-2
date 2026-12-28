class_name Lineman extends Clockman
## A long pole with a hook. He keeps you at its length: a poke that hooks you and hauls you in, a low sweep for whoever comes closer.
## After each he hangs over his pole for .8 s. Then the claw takes him; the Fan cuts the pole; inside its length he has little to say.
const DRAW := .62                          # seconds of announcement
const AIMS := .44                          # so long he still follows you with it
const OUT := .17                           # the thrust
const LOCK := .80                          # and how long he is stuck afterwards
const BACK := .45
const ARC := .36                           # the sweep
const POKE := 8.0
const SWEEP := 11.0
const BUTT := 5.0
const STICK := 9.0
const HAUL := 6.4                          # metres per second
const FAR_IN := 2.6                        # metres he hauls you
const CUT := .62                           # what is left of the pole before his hand
static var halves: Array = []              # the pole in two, worked out once
var pole: Node3D
var tip := 2.1                             # from the grip to the hook
var doing := ""
var stick := false
var at := Vector3(.30, 1.05, -.14)         # where his right hand holds it (body space, a Clockman's measure)
var dir := Vector3(.05, 1, -.15).normalized()
var slide := 0.0                           # how far he has pulled it back through his hands
var fore := .55                            # the left hand, before the right one
var hook_was := Vector3.ZERO
var arc_was := Vector3.ZERO
var pulled := 0.0
var hits := {"poke": 0, "sweep": 0}
var tries := {"poke": 0, "sweep": 0}

func _kind() -> void:
	kind = "lineman"
	files = ["res://assets/cast/lineman.glb"]
	full = 90
	walk = 1.2
	press = 2.7
	run = 3.8
	near_you = 3.1
	near_wait = 4.4
	strike_at = 1.6
	strike_damage = BUTT
	shoots = false

func _init() -> void: body = preload("res://scripts/foe_body.gd").new()

func _dressed() -> void:
	FoeParts.no_gun(self)
	pole = FoeParts.part("Pole")
	tip = -FoeParts.box(pole).position.z - .03
	model.add_child(pole)
	if halves.is_empty(): _halve()

func hook() -> Vector3: return pole.global_transform * Vector3(0, 0, -tip)
func locked() -> bool: return state == S.ACT and doing == "locked"

# ---------------------------------------------------------------- mind
func _fight(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	if stick:
		super(d, to, dist, toward)
		return
	if knows:
		last = player.global_position
		lost = 0
	else: lost += d
	if lost > 5:
		lose_him()
		return
	face = atan2(-to.x, -to.z) if knows else atan2(global_position.x - last.x, global_position.z - last.z)
	top = press if dist < 9 else run
	var side := Vector3(toward.z, 0, -toward.x) * strafe
	if randf() < d * .5: strafe = -strafe
	var near := near_you if game.may_press(self) else near_wait
	if not knows:
		if _flat(last - global_position) > 1.0:
			mv = _go(last)
			if not clear: face = atan2(-mv.x, -mv.z)
	elif dist > near + .35: mv = (_go(player.global_position) + side * (.3 if dist < 7 else 0.0)).normalized()
	elif dist < near - .6: mv = (-toward + side * .3).normalized() * .9       # keeps you at the length of his pole
	else: mv = side * .4
	if not (clear and knows and player.hp > 0 and cool <= 0 and game.may_strike()): return
	if forward().dot(toward) < .8: return
	if dist < strike_at:
		to_state(S.STRIKE)
		struck = false
		Fx.play("notice", global_position, -10)
	elif dist > 1.9 and dist < 2.75: _begin("sweep")
	elif dist >= 2.75 and dist < 3.55: _begin("poke")

func _begin(what: String) -> void:
	doing = what
	to_state(S.ACT)
	struck = false
	tries[what] += 1
	pulled = 0
	hook_was = Vector3.ZERO
	arc_was = Vector3.ZERO
	Fx.play("notice", middle(), -4)
	Fx.play("lamp_creak", middle(), -9, .15)

func _act(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	game.struck = game.time                    # nobody else begins a blow meanwhile
	lens = clampf(st / DRAW, 0, 1) if doing in ["poke", "sweep"] else 0.0
	match doing:
		"poke":
			if st < AIMS:
				face = atan2(-to.x, -to.z)
				goal_at = player.global_position + Vector3.UP * minf(1.1, player.height - .3)
			if st >= DRAW and st < DRAW + OUT:
				mv = forward()
				top = 5.2
				if st - d < DRAW:
					Fx.play("slash", middle(), -2)
					velocity += forward() * 4.0          # thrown into it; his feet catch up
			if st >= DRAW and st < DRAW + OUT + .05:
				var h := hook()
				if not struck and hook_was != Vector3.ZERO and _touches(hook_was, h, .36) and _open(): _catch()
				hook_was = h
			elif st >= DRAW + OUT + .05: _locks()
		"sweep":
			if st < AIMS: face = atan2(-to.x, -to.z)
			if st >= DRAW and st < DRAW + ARC:
				mv = forward()
				top = 1.6
				if st - d < DRAW: Fx.play("slash", middle(), 0, .2)
				var h := hook()
				if not struck and arc_was != Vector3.ZERO and player.global_position.y - Game.ground(player.global_position) < .38 and _swept(h) and _open():
					struck = true
					hits.sweep += 1
					player.hurt(SWEEP, global_position)
					var away := Basis(Vector3.UP, yaw) * Vector3(-1, 0, -.35)       # taken along by the pole
					player.velocity = away.normalized() * 5.5 + Vector3.UP * 1.6
					Fx.play("hit", player.global_position + Vector3.UP * .4, 0)
				arc_was = h
			elif st >= DRAW + ARC: _locks()
		"haul":
			# hand over hand: the hook brings you along, walls still stop you (it is only your speed)
			mv = -toward
			top = 3.0
			face = atan2(-to.x, -to.z)
			var v := Vector3(player.velocity.x, 0, player.velocity.z)
			pulled += maxf(0, v.dot(-toward)) * d
			if st > .62 or pulled > FAR_IN or dist < 1.15 or player.hp <= 0 or not _open():
				player.velocity *= Vector3(.35, 1, .35)
				_locks()
			else: player.velocity = Vector3(-toward.x * HAUL, player.velocity.y, -toward.z * HAUL)
		"locked":
			if st > LOCK:
				doing = "back"
				st = 0
		"back":
			face = atan2(-to.x, -to.z)
			if st > BACK:
				to_state(S.FIGHT)
				cool = randf_range(1.0, 1.9)
		_: to_state(S.FIGHT)

## His blow at close quarters: like the gunman's, but it goes where he looked a moment before, so a step aside is enough.
func _strike(_d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	if st < .36:
		face = atan2(-to.x, -to.z)
		if dist > 1.25: mv = toward * .5
	elif st > .44 and st < .58:
		mv = forward()
		top = 3.2
	if st > .53 and not struck:
		struck = true
		game.struck = game.time
		if dist < strike_at + .15 and FoeParts.before(self, .50) and player.hp > 0:
			player.hurt(strike_damage, global_position)
			Fx.play("hit", player.global_position, -2)
	if st > 1.15:
		to_state(S.FIGHT)
		cool = maxf(cool, .7)

func _locks() -> void:
	doing = "locked"
	st = 0
	if not struck: Fx.play("knock", hook(), -6)

func _catch() -> void:
	struck = true
	hits.poke += 1
	player.hurt(POKE, global_position)
	Fx.play("grab", player.global_position + Vector3.UP, 1)
	Fx.play("tin0", player.global_position + Vector3.UP, -4)
	doing = "haul"
	st = 0
	velocity = -forward() * 2.0                # his weight goes back at once

## Does this stretch of the hook's way touch you?
func _touches(a: Vector3, b: Vector3, r: float) -> bool:
	var f := player.global_position
	var q := Geometry3D.get_closest_points_between_segments(a, b, f + Vector3.UP * .35, f + Vector3.UP * (player.height - .1))
	return q[0].distance_to(q[1]) < r

## The outer part of the pole on its way round, between the last tick and this one.
func _swept(h: Vector3) -> bool:
	var f := player.global_position
	var hand := pole.global_transform.origin
	for k: float in [0.0, .5, 1.0]:
		var b := arc_was.lerp(h, k)
		var a := hand.lerp(b, .42)
		var p := Geometry2D.get_closest_point_to_segment(Vector2(f.x, f.z), Vector2(a.x, a.z), Vector2(b.x, b.z))
		if p.distance_to(Vector2(f.x, f.z)) < .36: return true
	return false

func _open() -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(middle(), player.global_position + Vector3.UP * 1.0, 1)).is_empty()

# ---------------------------------------------------------------- what the limbs do to it
func clasped(p: Player) -> bool:
	if pole == null or stick or state != S.FIGHT: return true                    # stuck, stunned, or he does not know: taken
	var to := p.global_position - global_position
	to.y = 0
	if to.length() < 2.6 or to.normalized().dot(forward()) < .35: return true     # inside the pole's length, or from behind
	# he strikes the claw aside, and it costs him his balance
	Fx.play("wood", hook(), -4)
	Fx.play("clang", hook(), -10)
	Fx.burst(p.limbs.tip[0], Vector3.UP, 8, Color("ffd9a0"), 4, .5, .3)
	p.limbs.shock(0, Vector3(.9, .5, .9))
	p.clasp_cd = .35
	p.throw_t = .30
	body.impulse(Vector3(2, -5, 0), Vector3(.2, 0, .8))
	cool = maxf(cool, .9)
	stun(.45)
	return false

func blade(p: Player) -> bool:
	if pole == null or stick or state >= S.HELD: return false
	var X := pole.global_transform
	for i in 10:
		var c := X * Vector3(0, 0, -lerpf(CUT, tip, i / 9.0) )
		if p._in_cut(p.cut, c - p.cam.global_position) and p._open(c):
			_cut_pole((Basis(Vector3.UP, p.yaw) * Vector3(randf_range(-.6, .6), .5, -.6)).normalized(), c)
			return true
	return false

func _cut_pole(way: Vector3, spot: Vector3) -> void:
	stick = true
	Fx.play("chop", spot, 1)
	Fx.burst(spot, way, 12, Color("ffb060"), 4, .6, .5)
	var X := pole.global_transform
	if halves.size() == 2:
		var bits: Array[Node3D] = [_half(halves[0]), _half(halves[1])]
		pole.queue_free()
		pole = bits[0]
		model.add_child(pole)
		pole.global_transform = X
		model.add_child(bits[1])
		bits[1].global_transform = X
		FoeParts.drop(bits[1], 3, way * 2.6 + velocity * .4, Vector3(randf_range(-2, 2), randf_range(-3, 3), randf_range(-2, 2)), game)
	near_you = 1.45
	near_wait = 3.6
	strike_at = 1.9
	strike_damage = STICK
	slide = 0
	if state == S.ACT: to_state(S.FIGHT)
	stun(.9)
	cool = 1.2
	game.on_alert(self)

static func _halve() -> void:
	var p := FoeParts.part("Pole")
	var parts: Array = []
	for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
		var mats: Array = []
		for i in m.mesh.get_surface_count(): mats.append(m.get_active_material(i))
		parts.append_array(Prop.Slicer.read(m.mesh, String(m.name).contains("_line"), mats))
	p.free()
	var got: Array = Prop.Slicer.slice(parts, Vector3.FORWARD, CUT, 0, Mats.get_mat("wood_edge"), Mats.get_mat("wood_dark"))
	if got.size() < 2: return
	# parts that do not touch each other come out as pieces of their own: put them back together, by side
	halves = [[], []]
	for q in got: halves[0 if -q.box.get_center().z < CUT else 1].append(q)
	if halves[0].is_empty() or halves[1].is_empty(): halves = []

func _half(all: Array) -> Node3D:
	var n := Node3D.new()
	for q in all:
		for m: ArrayMesh in [q.mesh, q.line]:
			if m == null: continue
			var g := MeshInstance3D.new()
			g.mesh = m
			g.layers = 1 if m == q.mesh else 8
			if m != q.mesh:
				g.name = "Half_line"
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.add_child(g)
	return n

func _let_go(v: Vector3) -> void:
	if pole == null: return
	FoeParts.drop(pole, 4.5 if not stick else 1.2, v, Vector3(randf_range(-1.5, 1.5), randf_range(-1.5, 1.5), randf_range(-1.5, 1.5)), game)
	pole = null

func grab(p: Vector3) -> void:
	super(p)
	_let_go(Vector3.UP * .6)

func _died(v: Vector3, _how: String) -> void: _let_go(v * .5)

# ---------------------------------------------------------------- what you see
func _process(d: float) -> void:
	super(d)
	if gone & 8: _let_go(Vector3.UP * .8)

func _upper(d: float, c: Dictionary) -> bool:
	if pole == null: return false
	var inv := model.global_basis.inverse()
	var goal := Vector3(.31, 1.06 + cos(c.w * 2) * .012 * c.amp, -.16)      # on his round it stands beside him like a mast
	var to := Vector3(.06 + c.arm * .03, 1, -.16 - c.lean_x * .4)
	var chest := Vector3(-.03 + c.lean_x + c.br * .02, -c.arm * .10, c.lean_z)
	var hips := Vector3(-sin(c.w) * .024 * c.amp, c.hy, 0)
	var head := Vector3(-.04, sin(st * .55) * .3, 0)
	var f := .55
	var k := 8.0
	var s := 0.0
	var free := gone & 4 != 0
	var you := (inv * (player.global_position + Vector3.UP * 1.05 - (model.global_position + Vector3.UP * 1.15 * body.tall))).normalized()
	you = Vector3(clampf(you.x, -.45, .45), clampf(you.y, -.35, .35), minf(you.z, -.5)).normalized()
	if stick:
		return _with_stick(d, c, chest, hips)
	match state:
		S.SUSPECT:
			to = Vector3(-.12, .75, -.7)
			goal = Vector3(.26, 1.04, -.10)
			chest += Vector3(-.06, -.2, 0)
		S.FIGHT:
			to = Vector3(-.13, .14, -1) + Vector3(0, you.y, 0)
			goal = Vector3(.26, 1.05 + c.br * .01, .02)
			chest += Vector3(-.10, -.36, 0)
			head = Vector3(c.pit * .5 - .04, .22, 0)
			f = .62
		S.STUN:
			to = Vector3(-.5, -.42, -.8)
			goal = Vector3(.28, .98, -.10)
			chest += Vector3(-.20, .2, .1)
			head = Vector3(.25, .3, .1)
		S.STRIKE:                              # too close for the hook: a short knock with the shaft
			k = 24.0
			var a := smoothstep(0, .42, st)
			var b := smoothstep(.44, .54, st)
			var e := smoothstep(.70, 1.1, st)
			to = Vector3(-.13, .14, -1).lerp(Vector3(-.75, .75, -.25), a).lerp(Vector3(-1, .12, -.12), b).lerp(Vector3(-.13, .14, -1), e)
			goal = Vector3(.26, 1.05, .02).lerp(Vector3(.32, 1.12, -.04), a).lerp(Vector3(.26, 1.22, -.42), b).lerp(Vector3(.26, 1.05, .02), e)
			chest = Vector3(.10 * a - .34 * b + .15 * e, -.30, 0)
		S.ACT:
			k = 13.0
			match doing:
				"poke":                        # the pole goes up over his head like a harpoon and stays there; then everything goes forward
					var a := smoothstep(0, .40, st)
					var b := smoothstep(DRAW, DRAW + OUT * .8, st)
					k = 13.0 if b == 0 else 60.0
					goal = Vector3(.26, 1.05, .02).lerp(Vector3(.27, 1.70, .20), a).lerp(Vector3(.12, 1.24, -.47), b)
					to = Vector3(-.13, .14, -1).lerp(Vector3(-.10, -.13, -1), a).lerp(you if st < DRAW else dir, b) + Vector3(0, sin(st * 60) * .006 * a * (1 - b), 0)
					if b > 0: to = _at_you(goal)
					chest = Vector3(.12 * a - .52 * b, -.80 * a + 1.15 * b, 0)
					hips = Vector3(0, -.08 - .08 * a - .06 * b, .15 * a - .32 * b)
					head = Vector3(-.08, .55 * a - .55 * b, 0)
					f = lerpf(lerpf(.62, .56, a), .42, b)
				"sweep":                       # twisted far round to his right, the hook low behind him; then it all unwinds
					var a := smoothstep(0, .42, st)
					var b := clampf((st - DRAW) / ARC, 0, 1)
					b = b * b * (3 - 2 * b)
					var ang := lerpf(-1.40, 1.35, b)
					k = 11.0 if st < DRAW else 90.0
					goal = Vector3(.26, 1.05, .02).lerp(Vector3(.38, .96, .02), a).lerp(Vector3(.08, .92, -.38), b)
					to = Vector3(-sin(ang), -.27, -cos(ang)) if a >= 1 else Vector3(-.13, .14, -1).lerp(Vector3(sin(1.40), -.27, -cos(1.40)), a)
					chest = Vector3(-.10 - .22 * b, -.95 * a + 1.70 * b, 0)
					hips = Vector3(0, -.10 - .12 * a, .05 * a - .12 * b)
					head = Vector3(-.05, .75 * a - .75 * b, 0)
					f = .52
				"haul":
					var q := sin(st * 16)
					goal = Vector3(.24, 1.08, -.18 + .10 * q)
					to = _at_you(goal)
					s = clampf(tip - _reach_of(goal), 0, tip - .7)
					chest = Vector3(.22 + .08 * q, -.30 + .22 * q, 0)
					hips = Vector3(0, -.14, .12)
					f = .50 - .12 * q
					k = 20.0
				"locked":                      # hangs over it, off balance
					goal = Vector3(.16, 1.06, -.42)
					to = Vector3(-.10, -.40, -1) if not hits_side else Vector3(-1.0, -.36, -.25)
					chest = Vector3(-.50, .32, .04)
					hips = Vector3(0, -.17, -.12)
					head = Vector3(.10, -.1, 0)
					f = .40
				"back":
					to = Vector3(-.13, .14, -1)
					goal = Vector3(.26, 1.05, .02)
					chest += Vector3(-.10, -.36, 0)
	hits_side = doing == "sweep" or hits_side and doing == "locked"
	var q := 1 - exp(-k * 1.5 * d)
	at = at.lerp(goal, q)
	dir = Limbs._toward(dir, to.normalized(), q) if dir.dot(to.normalized()) < .999 else to.normalized()
	slide = lerpf(slide, s, 1 - exp(-24 * d))
	fore = lerpf(fore, f, 1 - exp(-16 * d))
	body.glide("hip", hips, 14 if state != S.ACT else 20, d)
	body.glide("chest_rot", chest, 10 if state != S.ACT else 20, d)
	body.glide("head_rot", head, 9, d)
	_hold(d, free)
	return true

var goal_at := Vector3.ZERO                # where the poke goes: fixed .18 s before it does
var hits_side := false

## From the hand to your chest, in body space.
func _at_you(hand: Vector3) -> Vector3:
	return (model.global_transform.affine_inverse() * (goal_at if doing == "poke" else player.global_position + Vector3.UP * minf(1.1, player.height - .3)) - hand * body.tall).normalized()
func _reach_of(hand: Vector3) -> float:
	return (model.global_transform.affine_inverse() * (player.global_position + Vector3.UP * 1.1)).distance_to(hand * body.tall) - .25

## The pole through both hands: right one at the grip, left one before it. The thumbs lie along the shaft.
func _hold(d: float, one: bool) -> void:
	var grip := at * body.tall + body.push * .8
	var up := Vector3.UP if absf(dir.y) < .85 else Vector3.BACK
	pole.transform = Transform3D(Basis.looking_at(dir, up), grip - dir * slide)
	var down := Vector3(-.25, -1, -.15) if absf(dir.y) < .8 else Vector3(-.15, -.2, -1)
	down = (down - dir * down.dot(dir)).normalized()
	body.glide("two", 0.0, 12, d)
	var fast := 50.0 if state in [S.ACT, S.STRIKE] else 26.0
	body.glide("hand_r", at - down * .085, fast, d)
	body.glide("gun_dir", down, 22, d)
	body.glide("gun_top", dir, 40, d)
	if one: return
	if stick or absf(dir.y) > .72 and state < S.FIGHT:                          # the mast needs one hand
		body.glide("hand_l", Vector3(-.27, .97, -.08 + sin(phase * TAU) * -.12 * clampf(spd, 0, 1)), 8, d)
		body.glide("fing_l", Vector3(.05, -1, -.15), 8, d)
		body.glide("top_l", Vector3.FORWARD, 8, d)
		return
	var in_ := Vector3(.55, -.75, 0)
	in_ = (in_ - dir * in_.dot(dir)).normalized()
	body.glide("hand_l", at + dir * fore / body.tall - in_ * .085, fast, d)
	body.glide("fing_l", in_, 22, d)
	body.glide("top_l", dir, 40, d)

## Only a stick is left: held up like a club, brought down across you.
func _with_stick(d: float, c: Dictionary, chest: Vector3, hips: Vector3) -> bool:
	var goal := Vector3(.30, 1.24, -.18)
	var to := Vector3(-.05, .9, -.35)
	var head := Vector3(-.04, 0, 0)
	var k := 10.0
	match state:
		S.STRIKE:
			k = 26.0
			var a := smoothstep(0, .40, st)
			var b := smoothstep(.44, .55, st)
			var e := smoothstep(.70, 1.1, st)
			goal = goal.lerp(Vector3(.32, 1.66, .06), a).lerp(Vector3(-.02, 1.10, -.48), b).lerp(Vector3(.30, 1.24, -.18), e)
			to = to.lerp(Vector3(.25, .75, .6), a).lerp(Vector3(-.45, -.15, -.9), b).lerp(Vector3(-.05, .9, -.35), e)
			chest = Vector3(.18 * a - .58 * b + .36 * e, -.55 * a + 1.0 * b - .5 * e, 0)
			hips = Vector3(0, -.05 * a - .07 * b + .06 * e, .05 * a - .12 * b + .06 * e)
		S.STUN:
			goal = Vector3(.34, .98, -.10)
			to = Vector3(.2, -.6, -.7)
			chest += Vector3(-.22, .2, .1)
			head = Vector3(.3, .3, .1)
		S.FIGHT: chest += Vector3(-.10, -.25, 0)
	var q := 1 - exp(-k * 1.5 * d)
	at = at.lerp(goal, q)
	dir = Limbs._toward(dir, to.normalized(), q) if dir.dot(to.normalized()) < .999 else to.normalized()
	body.glide("hip", hips, 16, d)
	body.glide("chest_rot", chest, 12 if state != S.STRIKE else 24, d)
	body.glide("head_rot", head, 9, d)
	slide = -.12
	_hold(d, gone & 4 != 0)
	return true
