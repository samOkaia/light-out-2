class_name Glazier extends Clockman
## Carries the light. Keeps his distance and holds you in a beam: there you are not hidden and do not heal.
## 1.2 s of steady aim and the lamp flares white. Run across the beam and it cannot keep up. Break the lamp and he is only a frightened man.
const CONE := .235                         # half the width of the beam, radians
const INNER := .10                         # steady means: no further off than this
const FAR := 15.0
const STEADY := 1.2                        # seconds of steady aim until the flare
const REST := 4.2                          # and from one flare to the next aim
const FOLLOWS := .36                       # radians per second: slower than a running target at 7 m
const TURNS := 1.7                         # when he has lost you
const NEAR := 6.0
const LONG := 9.0
const ENERGY := 7.5
static var last_flare := -99.0
var lamp: Node3D
var pack: Node3D
var light := SpotLight3D.new()
var cone := MeshInstance3D.new()
var halo := MeshInstance3D.new()
var box := Area3D.new()
var lit := true
var way := Vector3.FORWARD                 # where the beam points, in the world
var burn := 0.0                            # seconds of steady aim so far
var rest := 1.5                            # seconds until he can start again
var on := 1.0                              # brightness, follows
var reach := FAR
var ray_in := 0.0
var flares := 0
var at := Vector3(.06, 1.0, -.20)          # its grip (behind, low) in body space, in a Clockman's measure
var mid := Vector3.ZERO                    # the middle of the lamp, from its grip
var clock := randf() * 9
var afraid := 0.0
var warned := false

func _kind() -> void:
	kind = "glazier"
	files = ["res://assets/cast/glazier.glb"]
	full = 80
	walk = 1.1
	press = 2.5
	run = 3.4
	near_you = 1.4
	near_wait = 4.0
	strike_at = 1.7
	strike_damage = 5
	shoots = false

func _init() -> void: body = preload("res://scripts/foe_body.gd").new()       # its left hand can turn freely

func _dressed() -> void:
	FoeParts.no_gun(self)
	lamp = FoeParts.part("GlazierLamp")
	var b := FoeParts.box(lamp)
	mid = Vector3(0, b.get_center().y, b.get_center().z)
	model.add_child(lamp)
	var front := Vector3(0, .10 if FoeParts.has("GlazierLamp") else 0.0, b.position.z + .10)
	light.position = front + Vector3(0, 0, -.03)
	light.light_color = Color("ffe2b0")
	light.light_energy = ENERGY
	light.spot_range = FAR
	light.spot_angle = rad_to_deg(CONE) * 1.12
	light.spot_attenuation = .75
	light.spot_angle_attenuation = .7
	light.light_volumetric_fog_energy = 0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 45
	light.distance_fade_length = 10
	lamp.add_child(light)
	cone.mesh = _cone_mesh(.17)
	cone.material_override = _air(false)
	halo.mesh = QuadMesh.new()
	halo.mesh.size = Vector2.ONE * 1.5
	halo.material_override = _air(true)
	for m: MeshInstance3D in [cone, halo]:
		m.position = front + Vector3(0, 0, -.02 if m == cone else -.06)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.layers = 4                           # not in the wet ground: it would be drawn twice
		lamp.add_child(m)
	halo.custom_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2)
	box.collision_layer = 16
	box.collision_mask = 0
	box.set_meta("lamp", self)                 # a bullet asks it like a street lamp: hit(dir)
	var c := CollisionShape3D.new()
	c.shape = SphereShape3D.new()
	c.shape.radius = .26
	c.position = mid
	box.add_child(c)
	lamp.add_child(box)
	if FoeParts.has("GlazierPack") or files.is_empty() or not ResourceLoader.exists(files[0]):
		pack = FoeParts.part("GlazierPack")
		var a := BoneAttachment3D.new()
		a.bone_name = "chest"
		sk.add_child(a)
		pack.transform = Transform3D(sk.get_bone_global_rest(body.id.chest).basis.inverse(), Vector3.ZERO)
		a.add_child(pack)
		pack.position = sk.get_bone_global_rest(body.id.chest).affine_inverse() * (sk.get_bone_global_rest(body.id.chest).origin + Vector3(0, .16, .13) * body.tall)
	way = forward()
	game.beams.append(self)

## Shared by all his kind, and kept by the street, not by the script: as a script's own (static) thing it made Godot hang when the game is quit.
func _air(h: bool) -> ShaderMaterial:
	var n := "beam_halo" if h else "beam_cone"
	if not game.has_meta(n):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/foe_beam.gdshader")
		m.set_shader_parameter("halo", 1.0 if h else 0.0)
		game.set_meta(n, m)
	return game.get_meta(n)

static var cones := {}
static func _cone_mesh(r0: float) -> ArrayMesh:
	if cones.has(r0): return cones[r0]
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r1 := r0 + tan(CONE) * FAR
	const N := 28
	for i in N + 1:
		var a := TAU * i / N
		var n := Vector3(cos(a), sin(a), (r1 - r0) / FAR).normalized()
		for z: float in [0.0, FAR]:
			s.set_normal(n)
			var r := lerpf(r0, r1, z / FAR)
			s.add_vertex(Vector3(cos(a) * r, sin(a) * r, -z))
	for i in N:
		for k: int in [0, 1, 2, 1, 3, 2]: s.add_index(i * 2 + k)
	cones[r0] = s.commit()
	return cones[r0]

func _exit_tree() -> void:
	super()
	if game: game.beams.erase(self)

func front() -> Vector3: return light.global_position

## How light his beam makes this spot (game.light_at asks).
func beam_at(p: Vector3) -> float:
	if not lit or asleep or on < .3 or state == S.DEAD: return 0.0
	var v := p - front()
	var l := v.length()
	if l > FAR or l < .05: return 0.0
	var a := v.angle_to(-lamp.global_basis.z)
	if a > CONE: return 0.0
	if not get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(front(), p, 1)).is_empty(): return 0.0
	return on * (1 - smoothstep(CONE * .8, CONE, a) * .5) * (1.1 - .6 * l / FAR)

# ---------------------------------------------------------------- mind
func _always(d: float) -> void:
	clock += d
	rest -= d
	afraid -= d
	if not lit: return
	var goal := forward()
	var rate := .7
	var from := front()
	match state:
		S.PATROL: goal = forward().rotated(Vector3.UP, sin(clock * .75) * .5) + Vector3.DOWN * .16
		S.SUSPECT:
			goal = (look + Vector3.UP - from).normalized().rotated(Vector3.UP, sin(clock * 1.3) * .16)
			rate = 1.3
		S.FIGHT, S.STRIKE:
			goal = (player.eye() + Vector3.DOWN * .25 if knows else last + Vector3.UP * 1.1) - from
			if not knows: goal = goal.rotated(Vector3.UP, sin(clock * 1.7) * .3)
			rate = FOLLOWS if way.angle_to(goal) < CONE * 1.35 else TURNS
		_:
			burn = 0
			return
	goal = goal.normalized()
	var off := way.angle_to(goal)
	if off > .0005:
		var ax := way.cross(goal)
		if ax.length() < 1e-5: ax = Vector3.UP
		way = way.rotated(ax.normalized(), minf(off, minf(rate, off * 7) * d)).normalized()
	var steady := state == S.FIGHT and knows and clear and off < INNER and rest <= 0 and from.distance_to(player.eye()) < 13 and absf(game.time - last_flare) > 1.6
	burn = burn + d if steady else maxf(0, burn - d * 1.6)
	if burn > STEADY - .5 and not warned:
		warned = true
		Fx.play("charge", from, 1)
	if burn < .4: warned = false
	if burn >= STEADY: flare()

## The flare: a white wall for a moment. Look away, or step out of the beam in time, and it does not get you.
func flare() -> void:
	burn = 0
	warned = false
	rest = REST
	flares += 1
	last_flare = game.time
	on = 2.2
	var to := (front() - player.cam.global_position).normalized()
	var k := smoothstep(.35, .85, player.ahead().dot(to))
	Fx.play("lamp_zap", front(), 2)
	Fx.play("blast", front(), -12)
	Fx.light(front() + way * .5, Color("fff4dc"), 10, 14)
	game.hud.white = maxf(game.hud.white, lerpf(.15, .80, k))          # .80 has gone after half a second
	player.flare = maxf(player.flare, 1.2)                              # and everybody sees you
	player.lean_v += Vector3(-.10, 0, .06) * k
	game.on_alert(self)
	body.impulse(Vector3(2.5, 0, 0), Vector3(0, 0, .5))

func _fight(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	if knows:
		last = player.global_position
		lost = 0
	else: lost += d
	if lost > 5:
		lose_him()
		return
	lens = clampf(burn / STEADY, 0, 1)
	var side := Vector3(toward.z, 0, -toward.x) * strafe
	if randf() < d * .3: strafe = -strafe
	top = press
	if lit:
		face = atan2(-way.x, -way.z)
		if not knows:
			if _flat(last - global_position) > 2.0: mv = _go(last)
		elif dist > LONG or not clear: mv = _go(player.global_position)
		elif dist < NEAR: mv = _back(toward, side)
		else: mv = side * .3
		if burn > .35: mv *= .25                # he plants his feet for it
		if clear and dist < strike_at and cool <= 0 and game.may_strike(): _shove()
	elif afraid > 0:                           # without his lamp he wants to get away, and then comes at you with his bare hands
		face = atan2(-to.x, -to.z)
		if dist < 9: mv = _back(toward, side)
		if dist < 1.3 and cool <= 0 and game.may_strike(): _shove()
	else: super(d, to, dist, toward)

func _shove() -> void:
	to_state(S.STRIKE)
	struck = false
	Fx.play("notice", global_position, -10)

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

## Backwards, and along the wall when there is one behind him.
func _back(toward: Vector3, side: Vector3) -> Vector3:
	var o := global_position + Vector3.UP * .9
	if get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - toward * 1.4, 1)).is_empty(): return (-toward + side * .3).normalized()
	return (side - toward * .2).normalized()

# ---------------------------------------------------------------- the lamp is a target
func hit(dir: Vector3) -> void:
	if not lit: return
	game.mark(false)
	shatter(dir)

func shatter(dir: Vector3) -> void:
	if not lit: return
	lit = false
	burn = 0
	afraid = 4.5
	game.beams.erase(self)
	var p := front()
	Fx.play("glass", p, 1)
	Fx.play("lamp_pop", p, -4)
	Fx.play("lamp_zap", p, -5)
	Fx.burst(p, dir * .4 + way * .6, 22, Color("fff0d0"), 5, .9, .8)
	Fx.burst(p, Vector3.UP * .6 + way * .5, 16, Color("ffb648"), 6, .5, .5)
	Fx.light(p + way * .3, Color("ffd090"), 7, 7)
	for n: Node in [light, cone, halo, box]: n.queue_free()
	FoeParts.tell(lamp, "on", 0.0)
	if state < S.HELD: stun.call_deferred(1.9)
	if state < S.DEAD: game.on_alert(self)

func _guard(dmg: float, dir: Vector3, p: Vector3, how: String) -> float:
	if not lit or how in ["held", "shield", "tear", "bled", "test", "head"]: return dmg
	var c := lamp.global_transform * mid
	var near := Geometry3D.get_closest_point_to_segment(c, p - dir, p + dir * .2).distance_to(c)
	if how == "slash" or how == "prop":
		if (player.global_position - global_position if how == "slash" else -dir).dot(forward()) > 0:
			shatter(dir)                       # he holds it before him: it takes most of the blow
			return dmg * .5
	elif near < .27: shatter(dir)
	return dmg

func _died(v: Vector3, _how: String) -> void:
	shatter(v.normalized())
	FoeParts.drop(lamp, 6, v * .6 + Vector3.UP * .8, Vector3(randf_range(-4, 4), 1, randf_range(-3, 3)), game)
	lamp = null

# ---------------------------------------------------------------- what you see
func _process(d: float) -> void:
	super(d)
	if lamp == null: return
	if state == S.HELD: _dangle(d)
	if not lit: return
	var want := 1.0
	if state in [S.STUN, S.HELD]: want = .55 + .25 * signf(sin(clock * 31 + st * 17))
	elif rest > REST - 1.3: want = .12                    # burnt out for a moment
	elif burn > .3: want = 1.0 + burn * .5 + .12 * sin(st * 70) * burn
	on = lerpf(on, want, 1 - exp(-(9 if on < 1.6 else 20) * d))
	var w := clampf((burn - .3) / .9, 0, 1)
	ray_in -= d
	if ray_in <= 0:
		ray_in = .1
		var o := front()
		var h := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o, o - lamp.global_basis.z * FAR, 1))
		reach = FAR if h.is_empty() else o.distance_to(h.position) + .4
	light.light_energy = ENERGY * on
	light.light_color = Color("ffe2b0").lerp(Color("fffaf0"), w)
	cone.set_instance_shader_parameter("power", .21 * on * (1 + w * .8))
	cone.set_instance_shader_parameter("reach", reach)
	cone.set_instance_shader_parameter("white", w)
	var face_you := clampf(-lamp.global_basis.z.dot((player.cam.global_position - front()).normalized()), 0, 1)
	halo.set_instance_shader_parameter("power", on * (.15 + .75 * pow(face_you, 6) + w * 1.2 * face_you))
	halo.set_instance_shader_parameter("white", w)
	halo.scale = Vector3.ONE * (1 + w * 1.1)
	FoeParts.tell(lamp, "on", clampf(on, 0, 1))

## Hanging in the claw: the lamp swings on its chest strap.
func _dangle(d: float) -> void:
	var c := bone_at("chest")
	var B := model.global_basis.orthonormalized()
	var p := c.origin + B * (Vector3(.03, -.06, -.22) * body.tall)
	var B2 := B * Basis.from_euler(Vector3(-.75 + sin(struggle) * .15, sin(struggle * .7) * .3, sin(struggle) * .12))
	var k := 1 - exp(-10 * d)
	lamp.global_transform = Transform3D(lamp.global_basis.orthonormalized().slerp(B2.orthonormalized(), k), lamp.global_position.lerp(p, 1 - exp(-25 * d)))
	way = -lamp.global_basis.z

func _upper(d: float, c: Dictionary) -> bool:
	var inv := model.global_basis.inverse()
	var hot := smoothstep(.15, .6, burn) if lit else 0.0
	var v := (inv * way).normalized()
	var goal := Vector3(.11, 1.02, -.17)
	var chest := Vector3(.02 + c.lean_x, -c.arm * .05, c.lean_z)
	var hips := Vector3(-sin(c.w) * .024 * c.amp, c.hy, .02)
	var head := Vector3(-.03, sin(st * .55) * .2, 0)
	if state == S.STRIKE:                      # shoves the whole lamp at you
		var a := smoothstep(0, .40, st)
		var b := smoothstep(.44, .54, st)
		var e := smoothstep(.70, 1.1, st)
		goal = Vector3(.08, 1.12, -.20) + Vector3(0, -.06, .10) * a * (1 - b) + Vector3(-.02, .04, -.24) * b * (1 - e)
		chest = Vector3(.18 * a - .46 * b + .28 * e, 0, 0)
		hips = Vector3(0, -.07 * a, .06 * a - .12 * b * (1 - e))
	elif state == S.STUN:
		goal = Vector3(.12, .84, -.20)
		chest += Vector3(-.26, .15, .10)
		head = Vector3(.35, .3, .1)
		if lit: way = way.slerp((forward() + Vector3.DOWN * .9).normalized(), 1 - exp(-6 * d))
	elif not lit:
		goal = Vector3(.10, .90, -.18)
		chest += Vector3(.10 if afraid > 0 else -.12, 0, 0)
	elif state == S.FIGHT:                     # the announcement: up to his face, knees bent, all his weight behind it
		goal = Vector3(.09, 1.10, -.19).lerp(Vector3(.06, 1.34, -.24), hot) + Vector3(sin(st * 61), sin(st * 53), 0) * .006 * hot
		chest += Vector3(.04 - .20 * hot, 0, 0)
		hips += Vector3(0, -.07 * hot, .05 * hot)
		head = Vector3(c.pit * .5 - .05 - .10 * hot, 0, 0)
	at = at.lerp(goal, 1 - exp(-(16 if state == S.STRIKE else 8) * d))
	if not lit: v = Vector3(0, -.75, -.65).normalized()
	elif state == S.STRIKE: v = Vector3(0, .05, -1)
	var B := Basis.looking_at(v, Vector3.UP)
	var here := at * body.tall + body.push * .8
	lamp.transform = Transform3D(lamp.transform.basis.orthonormalized().slerp(B, 1 - exp(-(30 if lit else 7) * d)), here)
	B = lamp.transform.basis
	body.glide("hip", hips, 14, d)
	body.glide("chest_rot", chest, 11, d)
	body.glide("head_rot", head, 9, d)
	if gone & 12: return true
	body.glide("two", 0.0, 9, d)
	if lit or state == S.STUN:                 # the right hand on the grip behind it, the left under its cheek
		var t := body.tall
		body.glide("hand_r", at + B * Vector3(.0, -.02, .085) / t, 30, d)
		body.glide("gun_dir", (B * Vector3(-.05, .0, -1)).normalized(), 18, d)
		body.glide("gun_top", B * Vector3(0, 1, .1), 18, d)
		body.glide("hand_l", at + B * Vector3(-.21, -.05, -.10) / t, 30, d)
		body.glide("fing_l", (B * Vector3(.25, .25, -1)).normalized(), 18, d)
		body.glide("top_l", B * Vector3(-.5, 1, .2), 18, d)
	elif state != S.STRIKE:                    # empty hands before his face while he is afraid, then fists
		var q := sin(st * 5) * .02
		body.glide("hand_r", Vector3(.20, 1.42 + q, -.30) if afraid > 0 else Vector3(.20, 1.24, -.28), 9, d)
		body.glide("hand_l", Vector3(-.20, 1.47 - q, -.27) if afraid > 0 else Vector3(-.17, 1.28, -.32), 9, d)
		body.glide("gun_dir", Vector3(-.15, 1, -.25) if afraid > 0 else Vector3(-.3, .5, -1), 9, d)
		body.glide("gun_top", Vector3(-.6, .2, .8) if afraid > 0 else Vector3(0, 1, .4), 9, d)
		body.glide("fing_l", Vector3(.1, .9, -.4) if afraid > 0 else Vector3(.3, .4, -.8), 9, d)
		body.glide("top_l", Vector3(.6, .2, .8) if afraid > 0 else Vector3(0, 1, .3), 9, d)
	else:
		var b := smoothstep(.44, .54, st) * (1 - smoothstep(.70, 1.1, st))
		body.glide("hand_r", Vector3(.20, 1.32, -.12).lerp(Vector3(.02, 1.36, -.52), b), 26, d)
		body.glide("hand_l", Vector3(-.17, 1.28, -.30), 12, d)
		body.glide("gun_dir", Vector3(-.2, .3, -1), 20, d)
		body.glide("gun_top", Vector3(-.7, .7, 0), 20, d)
	return true
