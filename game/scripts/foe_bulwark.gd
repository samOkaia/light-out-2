class_name Bulwark extends Clockman
## A door that walks. Whatever comes from the front stops on the shield: bullets, light things, slashes.
## Get round him (he turns slowly), cut low, throw something heavy, or let the claw take the shield: then it is yours to throw.
const TURNS := .95                         # radians per second behind the shield
const TURNS_FREE := 3.4
const COVER := .30                         # the shield covers what comes from within 72 degrees of his front
const LOW := .42                           # under it his legs are open
const HEAVY := 7.0                         # kilograms from which a thrown thing knocks him over
const WIND_UP := .54
const PUSH := .20
const SHOVE := 9.0
const BLOW := 14.0
const THROWN_BACK := 7.4
var shield: Node3D
var club: Node3D
var at := Vector3(-.28, .92, -.24)         # its grip in body space, in a Clockman's measure
var tilt := Vector3.ZERO
var ring := 0.0                            # it trembles after a hit
var marks: Array[MeshInstance3D] = []
var plate := AABB()
var free_hand := 0.0                       # seconds since it was taken

func _kind() -> void:
	kind = "bulwark"
	files = ["res://assets/cast/bulwark.glb"]
	full = 150
	walk = 1.0
	press = 1.75
	run = 2.5
	near_you = 1.25
	near_wait = 3.4
	strike_at = 1.95
	strike_damage = SHOVE
	shoots = false
	firm = .3
	girth = .05
	flies = .85
	stays = .8
	weight = 1.3
	step_db = 5

func _init() -> void: body = preload("res://scripts/foe_body.gd").new()

func _dressed() -> void:
	FoeParts.no_gun(self)
	shield = FoeParts.part("Shield")
	plate = FoeParts.box(shield)
	model.add_child(shield)
	if curve.is_empty(): _measure()
	club = FoeParts.part("Club")
	FoeParts.in_hand(self, club)

static var curve := PackedFloat32Array()       # how far forward the plate lies, from its middle to its edge
func _measure() -> void:
	curve.resize(8)
	curve.fill(9)
	for m: MeshInstance3D in shield.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).contains("_line"): continue
		for s in m.mesh.get_surface_count():
			for v: Vector3 in m.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]:
				var i := mini(7, int(absf(v.x) / plate.end.x * 8))
				if v.y < plate.position.y + .5: curve[i] = minf(curve[i], v.z)      # below the sun disc and the window it is plain
	for i in 8:
		if curve[i] > 1: curve[i] = curve[i - 1] if i else plate.position.z

func guarded() -> bool: return shield != null and state < S.HELD and state != S.STUN

# ---------------------------------------------------------------- what stops on it
func blocks(dir: Vector3, p: Vector3, how: String) -> bool:
	if not guarded() or how in ["held", "shield", "tear", "bled", "test", "blast"]: return false
	var gap := LOW + .05 + (.22 if state == S.STRIKE and st > .20 and st < WIND_UP else 0.0)      # he lifts it before he shoves
	if p.y - global_position.y < gap: return false
	var from := -dir
	if how == "slash": from = player.global_position - global_position      # the edge comes from you, whichever way it travels
	from.y = 0
	return from.normalized().dot(forward()) > COVER

func _guard(dmg: float, dir: Vector3, p: Vector3, how: String) -> float:
	if not blocks(dir, p, how): return dmg
	if how == "prop":
		var kg := _what_hit(p)
		if kg >= HEAVY:                        # too much for him: over he goes, shield and all
			Fx.play("clang", p, 2)
			Fx.burst(p, -dir, 14, Color("ffd9a0"), 5, .6, .4)
			_over.call_deferred(dir)
			return minf(dmg * .35, 45)
	_stopped(dir, p, how)
	return 0.0

func _over(dir: Vector3) -> void:
	if state >= S.HELD or bleed >= 0: return
	stun(2.1)
	player.topple(self, dir)

## The weight of the thing that hits him here. A thrown man counts as 80.
func _what_hit(p: Vector3) -> float:
	for q in game.props:
		if q.hot > 0 and q.global_position.distance_to(p) < .01:
			q.linear_velocity = q.linear_velocity.bounce(forward()) * .22 + Vector3.UP * 1.2       # drops off the steel
			return q.mass
	return 80.0

func _stopped(dir: Vector3, p: Vector3, how: String) -> void:
	ring = 1.0
	Fx.play("clang", p, 0 if how != "gun" else -4, .12)
	if how != "gun": Fx.play("hit", p, -6)
	var inv := shield.global_transform.affine_inverse()
	var o := inv * (p - dir)
	var v := inv.basis * dir
	var z := plate.position.z - .004
	if absf(v.z) > .05: o += v * ((z - o.z) / v.z)
	var a := plate.position + Vector3.ONE * .06
	var b := plate.end - Vector3.ONE * .06
	var on := Vector3(clampf(o.x, a.x, b.x), clampf(o.y, a.y, b.y), z)
	on.z = curve[mini(7, int(absf(on.x) / plate.end.x * 8))] - .006
	_mark(on, "hole" if how in ["gun", "head"] else "dent" if how == "prop" else "metal", randf_range(-.5, .5))
	var w := shield.global_transform * on
	Fx.burst(w, (forward() + Vector3.UP * .3).normalized(), 7 if how == "gun" else 16, Color("ffd9a0"), 5, .45, .3)
	Fx.light(w + forward() * .2, Color("ffc890"), 2.4, 4)
	var hard := 1.0 if how == "gun" else 2.6
	body.impulse(Vector3(.9 * hard, 0, 0), Vector3(0, 0, .35 * hard))
	velocity -= forward() * (.35 if how == "gun" else 1.6)
	if state < S.FIGHT: alert(true)

func _mark(p: Vector3, look: String, turn: float) -> void:
	var m: MeshInstance3D
	if marks.size() < 9:
		m = MeshInstance3D.new()
		m.mesh = QuadMesh.new()
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visibility_range_end = 16
		shield.add_child(m)
	else: m = marks.pop_front()
	marks.append(m)
	m.mesh.size = Vector2(.085, .085) if look == "hole" else Vector2(.17, .17) if look == "dent" else Vector2(.62, .15)
	m.material_override = _ink(look)
	m.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, turn), p - Vector3(0, 0, .002 * marks.size()))

static var inks := {}
static func _ink(look: String) -> StandardMaterial3D:
	if not inks.has(look):
		var m := StandardMaterial3D.new()
		m.albedo_texture = Dress._look(look)
		m.albedo_color = Color(.55, .57, .62)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = .5
		inks[look] = m
	return inks[look]

# ---------------------------------------------------------------- the claw
func clasped(p: Player) -> bool:
	if shield == null: return true
	var to := p.global_position - global_position
	to.y = 0
	if state == S.STUN or to.normalized().dot(forward()) < .2: return true      # from behind, or while it hangs aside: it takes the man
	_lose_shield(p)
	return false

func _lose_shield(p: Player) -> void:
	var t := shield.global_transform.orthonormalized()
	var k := Prop.make("Shield", t * plate.get_center(), game)
	k.basis = t.basis
	k.reset_physics_interpolation()
	for m in marks: m.reparent(k.body, false)
	marks.clear()
	shield.queue_free()
	shield = null
	p.holding = k
	k.take()
	p.limbs.eye.add_exception(k)
	p.did.lift += 1
	p.limbs.vel[0] *= .1
	p.lean_v += Vector3(-.12, -.08, .14)
	p.rumble(.6, .5, .15)
	Fx.play("shear", global_position + Vector3.UP, -2)
	Fx.play("clang", global_position + Vector3.UP, 0)
	Fx.burst(global_position + Vector3.UP * 1.2 + forward() * .3, forward(), 12, Color("ffd9a0"), 4, .5, .4)
	body.impulse(Vector3(-6, 5, 2), Vector3(.3, 0, -2.0))
	velocity += forward() * 3.2                                                  # dragged along by the strap
	_bare()
	if state < S.FIGHT: alert(true)
	stun(1.15)
	game.on_alert(self)

## Without it he is quicker, and open.
func _bare() -> void:
	free_hand = 0
	press = 3.1
	run = 3.9
	near_you = 1.5
	strike_at = 2.05
	strike_damage = BLOW
	firm = 0
	flies = .95

func _drop_shield(v: Vector3) -> void:
	if shield == null: return
	FoeParts.drop(shield, 22, v, Vector3(randf_range(-1, 1), randf_range(-1.5, 1.5), randf_range(-2, 2)), game)
	shield = null
	marks.clear()
	_bare()

func _drop_club(v: Vector3) -> void:
	if club == null: return
	var a := club.get_parent()
	FoeParts.drop(club, 1.6, v, Vector3(randf_range(-6, 6), 2, randf_range(-6, 6)), game)
	a.queue_free()
	club = null

func grab(p: Vector3) -> void:
	super(p)
	_drop_shield(Vector3.ZERO)

func _died(v: Vector3, _how: String) -> void:
	_drop_shield(v * .5)
	_drop_club(v * .7)

# ---------------------------------------------------------------- mind
func _slow(d: float) -> void:                  # the heavy thing turns with him
	free_hand += d
	var most := (TURNS if shield else TURNS_FREE) / 4.5
	face = yaw + clampf(angle_difference(yaw, face), -most, most)

func _fight(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	super(d, to, dist, toward)
	if state == S.STRIKE and forward().dot(toward) < .62: to_state(S.FIGHT)     # you are not before him
	if state == S.STRIKE:
		Fx.play("knock" if shield else "slash", middle(), -2, .2)
		if shield: Fx.play("clang", middle(), -15, .2)
	elif shield and knows and dist > near_you:
		if game.may_press(self): mv = _go(player.global_position)              # straight on, no dancing
	if shield: top = press if dist < 10 else run
	_slow(d)

func _strike(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	game.struck = game.time                    # nobody else starts one meanwhile
	if st < WIND_UP - .20: face = atan2(-to.x, -to.z)
	if st < WIND_UP:
		if dist > 1.5: mv = toward * .35
	elif st < WIND_UP + PUSH:
		mv = forward()
		top = 5.0 if shield else 3.4
		if st - d < WIND_UP: velocity += forward() * (3.8 if shield else 2.0)
	if st > WIND_UP + .04 and st < WIND_UP + PUSH + .05 and not struck:
		if player.hp > 0 and (dist < 1.40 and FoeParts.before(self, .50) if shield else st > WIND_UP + .08 and dist < strike_at + .1 and FoeParts.before(self, .52)):
			struck = true
			player.hurt(strike_damage, global_position)
			if shield:
				player.velocity = forward() * THROWN_BACK + Vector3.UP * 2.3
				Fx.play("clang", player.global_position + Vector3.UP, -3)
			Fx.play("hit", player.global_position, 0)
	if st > 1.30 if shield else st > 1.15:
		to_state(S.FIGHT)
		cool = maxf(cool, .7)
	_slow(d)

# ---------------------------------------------------------------- what you see
func _process(d: float) -> void:
	super(d)
	ring = maxf(0, ring - d * 4)
	if gone & 4: _drop_shield(Vector3.UP)
	if gone & 8: _drop_club(Vector3.UP)

func _upper(d: float, c: Dictionary) -> bool:
	if gone & 12: return false
	var goal := Vector3(-.36, 1.08, -.14)       # on his round it hangs at his side, broad to the street
	var turn := Vector3(0, 1.05, 0)
	var chest := Vector3(-.05 + c.lean_x, .06 - c.arm * .08, c.lean_z)
	var hips := Vector3(-sin(c.w) * .034 * c.amp, c.hy, 0)
	var head := Vector3(-.03, sin(st * .5) * .25, 0)
	var hand := Vector3(.31, 1.0 + cos(c.w * 2) * .012 * c.amp, -.02 + c.arm * .07)
	var stick := Vector3(.1, -.75, -.65)       # which way the club points
	var fing := Vector3(.05, -.65, -.75)
	var k := 9.0
	body.glide("two", 0.0, 9, d)
	match state:
		S.SUSPECT:
			goal = Vector3(-.18, 1.08, -.32)
			turn = Vector3(0, .5, 0)
		S.FIGHT:
			if shield:                         # behind the door, only his visor above it, the club cocked at his shoulder
				goal = Vector3(-.03, 1.10 + cos(c.w * 2) * .012 * c.amp, -.42)
				turn = Vector3(-.05, sin(c.w) * .04 * c.amp, sin(c.w) * .03 * c.amp)
				chest += Vector3(-.16, .18, 0)
				hips.y -= .07
				head = Vector3(c.pit * .4 + .05, -.15, 0)
				hand = Vector3(.36, 1.26, .02)
				stick = Vector3(.12, .92, .30)
				fing = Vector3(-.1, .5, -.85)
			else:
				chest += Vector3(-.12, -.18, 0)
				head = Vector3(c.pit * .6 - .05, .1, 0)
				hand = Vector3(.33, 1.30, -.10)
				stick = Vector3(.15, .85, -.25)
				fing = Vector3(-.2, .5, -.85)
		S.STUN:
			goal = Vector3(-.44, 1.02, -.02)
			turn = Vector3(.15, 1.25, .28)
			chest += Vector3(-.22, .3, .1)
			head = Vector3(.2, .3, .1)
			hand = Vector3(.42, 1.05, -.05)
			stick = Vector3(.5, -.4, -.6)
		S.STRIKE:
			k = 26.0
			var a := smoothstep(0, .42, st)
			var b := smoothstep(WIND_UP, WIND_UP + .10, st)
			var e := smoothstep(WIND_UP + .34, 1.25, st)
			if shield:                         # announced: heaves it up and tips it back over himself, his legs bare, then slams it into you
				goal = Vector3(-.03, 1.10, -.42) + Vector3(-.03, .24, .10) * a * (1 - b) + Vector3(.03, .10, -.17) * b * (1 - e)
				turn = Vector3(.48 * a * (1 - b) - .16 * b * (1 - e), .22 * a * (1 - b), .10 * a * (1 - b))
				chest = Vector3(-.16 + .22 * a - .52 * b + .30 * e, .18 + .75 * a - 1.0 * b + .25 * e, 0)
				hips = Vector3(0, -.09 - .11 * a + .04 * b + .06 * e, .10 * a - .22 * b + .12 * e)
				head = Vector3(.0, -.3 * a, 0)
				hand = Vector3(.38, 1.20, .14)
				stick = Vector3(.2, .85, .45)
				fing = Vector3(.1, .4, -.85)
			else:                              # the club goes right up over his head, stays there, comes down
				hand = Vector3(.33, 1.30, -.10).lerp(Vector3(.30, 1.78, .02), a).lerp(Vector3(.02, 1.02, -.50), b).lerp(Vector3(.33, 1.24, -.16), e)
				stick = Vector3(.15, .85, -.25).lerp(Vector3(.10, .55, .85), a).lerp(Vector3(-.15, -.35, -.95), b).lerp(Vector3(.15, .85, -.25), e)
				fing = Vector3(-.2, .5, -.85).lerp(Vector3(-.1, .9, -.4), a).lerp(Vector3(-.2, -.75, .2), b).lerp(Vector3(-.2, .5, -.85), e)
				chest = Vector3(.24 * a - .72 * b + .44 * e, -.42 * a + .72 * b - .45 * e, 0)
				hips = Vector3(0, -.05 * a - .10 * b + .10 * e, .06 * a - .14 * b + .08 * e)
				head = Vector3(-.12 * a + .1 * b, .1, 0)
	body.glide("hip", hips, 16, d)
	body.glide("chest_rot", chest, 12 if state != S.STRIKE else 24, d)
	body.glide("head_rot", head, 8, d)
	body.glide("hand_r", hand, k, d)
	body.glide("gun_top", stick, k, d)
	body.glide("gun_dir", fing, k, d)
	if shield:
		var q := 1 - exp(-(7.0 if state != S.STRIKE else 24.0) * d)
		at = at.lerp(goal, q)
		tilt = tilt.lerp(turn, q)
		var B := Basis.from_euler(tilt + Vector3(sin(st * 90), 0, sin(st * 77)) * .025 * ring * ring)
		shield.transform = Transform3D(B, at * body.tall + body.push * .8)
		body.glide("hand_l", at + B * Vector3(-.075, .0, .045) / body.tall, 26, d)
		body.glide("fing_l", (B * Vector3(1, .05, -.25)).normalized(), 16, d)
		body.glide("top_l", B * Vector3(0, 1, .1), 16, d)
	elif state == S.STRIKE:
		body.glide("hand_l", Vector3(-.30, 1.20, -.22), 10, d)
		body.glide("fing_l", Vector3(.3, .3, -.9), 10, d)
		body.glide("top_l", Vector3(0, 1, .2), 10, d)
	else:
		body.glide("hand_l", Vector3(-.24, 1.20, -.30), 9, d)
		body.glide("fing_l", Vector3(.3, .35, -.9), 9, d)
		body.glide("top_l", Vector3(0, 1, .2), 10, d)
	return true
