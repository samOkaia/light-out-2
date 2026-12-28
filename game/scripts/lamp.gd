class_name Lamp extends Node3D
## A Noonday street lamp. Can be shot out, struck off its neck, or have its light drunk by the Clasp.
## Drinking, for the caller: drink_start() when the claw closes, then every frame drink(k, claw) with k 0..1 and
##   limbs.want[0] = lamp.grip(k, camera position): where the palm should be, tugging included. go_dark("drunk") at k = 1, drink_stop() when interrupted.
signal went_dark(lamp: Lamp, how: String)
const RADIUS := 7.6
const DRINK := 1.15                        # seconds a whole drink should last
const TIP := Vector3(0, 4.35, 1.15)        # the hinge under the swan neck
const LONG := .43                          # from the hinge to the bulb
const DROP := .24                          # free cable once the hinge has gone
const AMBER := Color("ffb060")
var alive := true; var whole := true; var light := SpotLight3D.new(); var fill := OmniLight3D.new(); var model: Node3D
var head := Area3D.new()
var strength := 1.0                        # 1 as built, less after a hit or a broken-off drink: game.light_at may multiply by it
var state := ""                            # "", "hurt", "crushed", "shot", "torn"
var look := randf() * .25
var beat := randf() * 9.0; var wind := 1.0; var pace := randf_range(.7, 1.0)
var part := {}                             # the pieces from make_lamp.py
var still: MeshInstance3D                  # the head's shadow when far away
var busy := false                          # something moves that is not the wind
var a := Vector2.ZERO; var av := Vector2.ZERO          # tilt of the hanging head away from the wind's sway
var n := Vector3.ZERO; var nv := Vector3.ZERO          # how far the swan neck is bent
var turn := 0.0; var turn_v := 0.0
var held := false; var off := Vector3.ZERO; var hold_c := Vector3.ZERO; var claw_at := Vector3.ZERO; var kk := 0.0; var got := 0.0      # got: how much has been drunk
var snapped := false; var cable := 0.0; var crook := 0.0
var squash := 0.0; var squash_to := 0.0
var clock := 0.0; var done_t := -1.0; var ev := 0; var smoke_t := 0.0; var mains := 9.0; var mains_deep := 0.0
var heat := 1.0; var on := 1.0; var bad := 0.0
var near: Array[MeshInstance3D] = []       # houses on the same mains
var loose: RigidBody3D

func _ready() -> void:
	add_to_group("lamps"); physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	model = preload("res://assets/lamp.glb").instantiate(); add_child(model)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		part[String(m.name)] = m
		for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, _paint(m.mesh.surface_get_material(i).resource_name))
		m.layers = 8 if m.name.ends_with("_line") else 1
		if m.name.ends_with("_line") or m.name in ["Bulb", "Stump", "Frayed", "Cable"]: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if m.name in ["Stump", "Frayed", "Cable"]: m.visible = false
	part.Bulb.visibility_range_end = 26.0
	for q: String in ["Head_line", "Bulb", "Stump"]: part[q].reparent(part.Head, false); part[q].transform = Transform3D.IDENTITY
	# the hanging head sways, and its cage throws moving bars on the street. Far away nobody sees that, but it would have
	# every lamp shadow drawn anew in every frame: there a still copy casts instead. It keeps the one-sided materials: two-sided ones would shut the light in
	still = MeshInstance3D.new(); still.mesh = part.Head.mesh
	for i in still.mesh.get_surface_count(): still.set_surface_override_material(i, part.Head.get_surface_override_material(i))
	still.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; still.position = TIP; still.visible = false; add_child(still)
	light.light_color = AMBER
	light.light_energy = 9.0
	light.spot_range = 9.5
	light.spot_angle = 60
	light.spot_attenuation = 0.8
	light.shadow_enabled = true
	light.shadow_bias = .04
	light.distance_fade_enabled = true        # the light itself never fades; its shadow does where it is a few pixels
	light.distance_fade_begin = 90
	light.distance_fade_shadow = 26
	light.distance_fade_length = 8
	add_child(light)
	fill.light_color = Color("ff9a48")
	fill.light_energy = 1.3
	fill.omni_range = 6.5
	add_child(fill)
	_light_home()
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = CylinderShape3D.new()
	c.shape.radius = .2
	c.shape.height = 4.3
	c.position.y = 2.15
	b.add_child(c)
	add_child(b)
	b.add_to_group("solid")
	head.collision_layer = 16
	head.collision_mask = 0
	head.position = TIP + Vector3.DOWN * .40
	var hc := CollisionShape3D.new()
	hc.shape = SphereShape3D.new()
	hc.shape.radius = .5
	head.add_child(hc)
	add_child(head)
	head.set_meta("lamp", self)
	LampFx.at(get_parent())
	_pose()

static var own := {}
static func _paint(m: String) -> Material:
	m = m.get_slice(".", 0)
	if not m in ["glow_refl", "glow_fil", "glass_lamp"]: return Mats.get_mat(m)
	if not own.has(m):
		own[m] = ShaderMaterial.new(); own[m].shader = preload("res://shaders/lamp_glass.gdshader") if m == "glass_lamp" else preload("res://shaders/lamp_glow.gdshader")
		if m == "glow_fil": own[m].set_shader_parameter("wire", 1.0)
	return own[m]

func ground_point() -> Vector3: return to_global(Vector3(0, 0, 1.15))
func _fx() -> LampFx: return LampFx.at(get_parent())
func _middle() -> Vector3: return part.Head.global_transform * Vector3(0, -LONG, 0)
func _low() -> float: return global_position.y + (.0 if loose == null else .02)
func _say(s: String, db: float, vary := .07) -> void: if is_instance_valid(Fx.me): Fx.play(s, _middle(), db, vary)
func _wake() -> void: busy = true; still.visible = false; part.Head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON; set_process(true)

# ---------------------------------------------------------------- every frame
func _process(d: float) -> void:
	beat += d * pace
	if not busy:
		look -= d
		if look <= 0:
			look = .25
			var c := get_viewport().get_camera_3d()
			if c:
				var l := c.global_position.distance_to(head.global_position)
				if still.visible != (l > (15.0 if still.visible else 17.0)):
					still.visible = not still.visible
					part.Head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if still.visible else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	clock += d
	if busy: _move(d)
	if busy or not alive or state != "" or mains < .5: _glow(d)
	_pose()
	if not alive and not busy and heat <= 0 and done_t > 5.0: set_process(false)      # finished: costs nothing from here on

func _sway() -> Vector2: return Vector2(.055 * sin(beat * 1.571), .04 * sin(beat * 3.142 + .6)) * wind
static func _dir(t: Vector2) -> Vector3:
	var l := minf(t.length(), 1.9); return Vector3.DOWN if l < 1e-5 else Vector3(t.x / t.length() * sin(l), -cos(l), t.y / t.length() * sin(l))
static func _tilt(v: Vector3) -> Vector2:
	var f := Vector2(v.x, v.z); return Vector2.ZERO if f.length() < 1e-5 else f.normalized() * atan2(f.length(), -v.y)

## Springs in fixed small steps, so the swing is the same at every frame rate.
func _move(d: float) -> void:
	if not alive: wind = move_toward(wind, 0, d * .22)
	squash = lerpf(squash, squash_to, 1 - exp(-26 * d)); cable = move_toward(cable, DROP if snapped else 0.0, d * 1.6); crook = move_toward(crook, 0.72 if snapped else 0.0, d * 2.6)
	if held: _follow(d); return
	var left := d
	while left > 1e-6:
		var s := minf(left, 1.0 / 240); left -= s
		var was := nv; nv += (-n * 520 - nv * 5.5) * s; n += nv * s; var acc := (nv - was) / s
		var w := 26.0 if snapped else 34.0; av += (-a * w * (sin(minf(a.length(), 3)) / maxf(a.length(), .001)) - av * (.95 if snapped else .7) - Vector2(acc.x, acc.z) * 1.5) * s; a += av * s
		av -= av.limit_length(.10 * s); turn_v += (-turn * 5.0 - turn_v * 1.3) * s; turn_v = move_toward(turn_v, 0, .06 * s); turn += turn_v * s
	if a.length() + av.length() * .3 < .006 and nv.length() + n.length() * 10 < .02 and absf(turn) + absf(turn_v) < .03 and absf(squash - squash_to) < .01 and (alive or wind <= 0):
		a = Vector2.ZERO; av = Vector2.ZERO; n = Vector3.ZERO; nv = Vector3.ZERO; turn = 0; turn_v = 0; squash = squash_to; busy = false

## In the claw: the head goes where the palm goes, the neck gives as far as it must.
func _follow(d: float) -> void:
	var c := to_local(hold_c); var rest := TIP + Vector3.DOWN * LONG; c = rest + (c - rest).limit_length(.62)
	var old := n; var dir := (c - TIP).normalized()
	var want := (c - dir * LONG - TIP).limit_length(.30) if not snapped else (c - dir * (LONG + DROP) - TIP).limit_length(.30) * .5
	n = n.lerp(want, 1 - exp(-22 * d)); nv = ((n - old) / maxf(d, .001)).limit_length(3)
	var t := _tilt((c - TIP - n).normalized()) - _sway(); var o := a; a = a.lerp(t, 1 - exp(-24 * d)); av = ((a - o) / maxf(d, .001)).limit_length(4)
	turn = lerpf(turn, .30 * sin(kk * 9.0) * minf(kk * 5, 1) + .5 * kk, 1 - exp(-14 * d))

func _pose() -> void:
	var tilt := _sway() + a; var dir := _dir(tilt); var tip := TIP + n; var top := tip
	var b := Basis(Quaternion(Vector3.DOWN, dir)) * Basis(Vector3.UP, turn)
	if cable > 0: top = tip + dir * cable
	if crook > 0: b = b * Basis(Vector3(.5, 0, .87).normalized(), crook)
	if loose == null: part.Head.transform = Transform3D(b, top)
	if cable > 0 and loose == null:
		part.Cable.visible = true; part.Cable.transform = Transform3D(Basis(Quaternion(Vector3.DOWN, dir)).scaled_local(Vector3(1, cable + .03, 1)), tip + dir * .0 + Vector3(0, .02, 0))
	if not busy: return
	for p: String in ["Post", "Post_line"]:
		for i in 3: part[p].set_blend_shape_value(i, n[i])
	for p: String in ["Head", "Head_line"]: part[p].set_blend_shape_value(0, squash)
	if alive and state != "" or held: _light_follow(b, top)

func _light_home() -> void:
	light.position = TIP + Vector3.DOWN * LONG; light.rotation = Vector3(-PI / 2, 0, 0); fill.position = TIP + Vector3.DOWN * .75

func _light_follow(b: Basis, top: Vector3) -> void:
	light.transform = Transform3D(b.orthonormalized() * Basis(Vector3.RIGHT, -PI / 2), top + b * Vector3(0, -LONG, 0))
	if not held: fill.position = top + b * Vector3(0, -.75, 0)

static func _noise(t: float) -> float: return .5 + .5 * sin(t * 23.0 + 2.1 * sin(t * 7.3)) * sin(t * 41.0 + 1.3 * sin(t * 17.0))

# ---------------------------------------------------------------- light
func _glow(d: float) -> void:
	var f := _fx()
	if mains < .5: mains += d; _dip()
	if held:
		var e := smoothstep(.12, .97, kk); got = maxf(got, e); on = strength * pow(1 - e, .85) + .02; heat = lerpf(1.0, .40, smoothstep(.15, 1.0, kk))
		var shake := lerpf(.75, .30, e); var fl := 1 - shake * smoothstep(.55, .85, _noise(clock * 1.35)) * smoothstep(.0, .05, kk); var surge := .35 * exp(-kk * 30)
		_shine(maxf(.06, on) * (fl + surge), e, fl)
		var p := to_local(claw_at); fill.position = fill.position.lerp(p, 1 - exp(-12 * d)); fill.light_color = Color("ff9a48").lerp(Color("3a62ff"), smoothstep(.15, .6, e)); fill.light_energy = lerpf(1.3 * fl, 3.4, smoothstep(.1, .6, e)); fill.omni_range = lerpf(6.5, 4.0, e)
	elif alive:                                    # damaged but still burning
		var fl := 1 - bad * smoothstep(.70, .90, _noise(clock * .43)) * (.4 + .6 * _noise(clock * 1.9)); on = strength; heat = lerpf(.55, 1.0, strength); _shine(strength * fl, 0.0, fl); fill.light_energy = 1.3 * strength * fl
	else:
		done_t += d
		if state == "crushed":
			heat = .40 * exp(-maxf(0, done_t - .10) / 1.5) if done_t < 5.5 else 0.0; on = 0.0
			light.visible = done_t < .07; light.light_energy = 7.0; light.light_color = Color("c8d4ff"); light.spot_angle = 50        # one last cold flash as the bulb caves in
			fill.light_energy = 3.4 * exp(-done_t * 7); fill.visible = done_t < .6
			part.Bulb.set_blend_shape_value(0, smoothstep(.0, .07, done_t)); part.Bulb.set_instance_shader_parameter("soot", smoothstep(.02, .08, done_t))
		else:
			var fl := float(_noise(done_t * 3.1) > .5) * float(done_t < .32); heat = maxf(.7 * fl, .45 * exp(-done_t / .5) if done_t < 2 else 0.0); on = .25 * fl
			light.visible = fl > 0; light.light_energy = 5.0; fill.visible = fl > 0 and loose == null; fill.light_energy = .8
		smoke_t -= d
		if done_t > .05 and done_t < 3.2 and smoke_t <= 0:
			smoke_t = .13 + done_t * .05; f.throw(LampFx.SMOKE, _middle() if loose == null else to_global(TIP + Vector3.DOWN * .15), Vector3(0, 1, 0), 1, .22, .3, .075, 2.4, 0)
	for p: String in ["Head", "Bulb", "Stump"]: part[p].set_instance_shader_parameter("on", on); part[p].set_instance_shader_parameter("heat", heat * (.8 + .2 * _noise(clock)) if alive else heat)

func _shine(v: float, e: float, _f: float) -> void:
	light.light_energy = 9.0 * v; light.visible = v > .01; light.spot_angle = lerpf(60, 16, pow(e, 1.1)); light.light_color = AMBER.lerp(Color("ff5a1c"), smoothstep(.1, .55, e)).lerp(Color("ff2408"), smoothstep(.55, 1.0, e))

## Everything on the same mains sags for a moment: the windows nearby and the other lamps.
func _sag(deep: float) -> void:
	mains = 0; mains_deep = deep
	if near.is_empty():
		for m: MeshInstance3D in get_parent().find_children("*", "MeshInstance3D", true, false):
			if m.name in ["L1", "L2", "L3", "L4", "L5", "R1", "R2", "R3", "R4", "R5", "Hotel", "Alley"] and (m.global_transform * m.get_aabb()).grow(3.0).has_point(head.global_position): near.append(m)
	for l: Node in get_tree().get_nodes_in_group("lamps"):
		if l != self and l.alive and not l.held and l.global_position.distance_to(global_position) < 22: l.mains = 0; l.mains_deep = deep * .5

func _dip() -> void:
	var v := 1.0 if mains >= .45 else 1 - mains_deep * (1 - smoothstep(.10, .45, mains)) * (.55 + .45 * _noise(mains * 3.0 + .3))
	for m in near: m.set_instance_shader_parameter("on", v)
	if not held and alive and state == "":
		on = v; light.light_energy = 9.0 * v; fill.light_energy = 1.3 * v
		if mains >= .5: on = 1.0; light.light_energy = 9.0; fill.light_energy = 1.3

# ---------------------------------------------------------------- the Clasp drinks
## Where the palm belongs at moment k: under the cage, pulling towards the drinker and down, with jerks as the metal gives.
func grip(k: float, from: Vector3) -> Vector3:
	var home := to_global(TIP + Vector3.DOWN * (LONG + .20)); var to := from - home; to.y = 0; to = to.normalized()
	var pull := .05 * smoothstep(0, .10, k) + .13 * smoothstep(.12, .75, k); var down := .02 + .07 * smoothstep(.12, .75, k)
	for q: Array in [[.36, .035], [.60, .045], [.80, .10]]:
		var t: float = (k - q[0]) / .10; if t > 0: pull += q[1] * (1 - exp(-t * 4) * cos(t * 7)); down += q[1] * .7 * (1 - exp(-t * 4) * cos(t * 7))
	return home + to * pull + Vector3.DOWN * down

func drink_start() -> void:
	if not alive or held: return
	held = true; kk = 0; ev = 0; got = 0; whole = false; off = Vector3.INF; _wake()
	if state == "": state = "hurt"
	squash_to = maxf(squash_to, .20); _crack(1.0)
	var f := _fx(); var m := _middle(); var g := _low()
	f.throw(LampFx.SPARK, m + Vector3.UP * .2, Vector3(0, .1, 0), 14, 2.6, 1.0, .0035, .55, g)
	f.throw(LampFx.DROP, m + Vector3.UP * .1, Vector3(0, .1, 0), 26, 1.5, 1.1, .0040, 1.3, g)
	f.throw(LampFx.SMOKE, m + Vector3.UP * .2, Vector3(0, -.6, 0), 4, .5, .9, .10, .8, g); f.throw(LampFx.GLASS, m + Vector3.DOWN * .1, Vector3(0, -.2, 0), 5, 1.2, .8, .012, 2.5, g)
	_say("lamp_bite", 0); _sag(.55)
	if is_instance_valid(Fx.me): f.sing(m)

## k runs from 0 to 1 while the claw swallows the light.
func drink(k: float, claw: Transform3D) -> void:
	if not alive: return
	if not held: drink_start()
	kk = clampf(k, 0, 1); claw_at = claw.origin
	if off == Vector3.INF: off = (_middle() - claw.origin).limit_length(.30)
	hold_c = claw.origin + off
	var f := _fx(); var m := _middle(); var g := _low(); var back := claw.basis.z.normalized()
	if kk > .06: f.pull(m, claw.origin, back, ground_point(), smoothstep(.06, .30, kk) * 1.4, tan(deg_to_rad(light.spot_angle)) * 2.6)
	var steps: Array = [[.36, .42, 7], [.60, .68, 9], [.80, .88, 18]]
	if ev < 3 and kk >= steps[ev][0]:
		squash_to = maxf(squash_to, steps[ev][1]); f.throw(LampFx.SPARK, m + Vector3.UP * .22, Vector3(0, .2, 0), steps[ev][2], 2.6, 1.0, .0035, .6, g); f.throw(LampFx.DROP, m + Vector3.UP * .15, Vector3.ZERO, 7, 1.0, 1.0, .004, 1.2, g)
		if ev == 2: snapped = true; _say("lamp_zap", -3); _sag(.35)
		else: _say("lamp_creak", -6, .16)
		ev += 1

## The drinker had to let go: the lamp is left bent and weak, and keeps flickering.
func drink_stop() -> void:
	if not alive or not held: return
	held = false; strength = clampf(strength * (1 - 1.1 * got), .20, 1.0); bad = lerpf(.6, .95, got); got = 0; _fx().end_pull(); _fx().drain.stop(); _wake()
	fill.light_color = Color("ff9a48"); fill.omni_range = 6.5; _say("lamp_creak", -8, .2)

# ---------------------------------------------------------------- shots and blows
func _crack(v: float) -> void: part.Bulb.set_instance_shader_parameter("crack", v)

func _knock(dir: Vector3, v: float) -> void:
	var l := global_basis.inverse() * dir; av += Vector2(l.x, l.z) * v; nv += Vector3(l.x, l.y * .5, l.z) * v * .10; turn_v += v * .5 * (1 if l.x > 0 else -1); _wake()

## First bullet cracks the glass, the second one kills the light. Later ones only make it swing.
func hit(dir: Vector3) -> void:
	if state == "torn": return
	_knock(dir, 3.2); var f := _fx(); var m := _middle()
	if not alive: _say("tin0", -8, .15); f.throw(LampFx.SPARK, m, -dir, 5, 2.5, .8, .003, .35, _low()); return
	if held: return
	if whole:
		whole = false; state = "hurt"; strength = .82; bad = .75; _crack(1.0); _say("glass", -6)
		f.throw(LampFx.GLASS, m, dir * .3 + Vector3.DOWN * .3, 9, 2.4, .9, .014, 3, _low()); f.throw(LampFx.SPARK, m, dir * .3, 6, 2.4, 1, .003, .45, _low()); f.throw(LampFx.DROP, m, Vector3.ZERO, 12, 1.2, 1, .004, 1.2, _low())
	else: _shot_out(dir)

func _shot_out(dir: Vector3) -> void:
	var f := _fx(); var m := _middle(); var g := _low(); _open(); _say("glass", 2); _say("lamp_zap", -5)
	for p: String in ["Head", "Head_line"]: part[p].set_blend_shape_value(1, 1.0)
	f.throw(LampFx.GLASS, m, dir * .5 + Vector3.DOWN * .2, 34, 3.4, .9, .018, 4.5, g); f.throw(LampFx.SPARK, m, dir * .3, 26, 3.2, 1, .0038, .75, g); f.throw(LampFx.DROP, m, Vector3.ZERO, 12, 1.4, 1, .004, 1.2, g)
	_knock(dir, 2.4); state = "shot"; go_dark("broken")

func _open() -> void: part.Bulb.visible = false; part.Stump.visible = true

## A heavy blow: the head comes off its neck and falls in the street.
func smash(dir: Vector3) -> void:
	if not alive: return
	if held: drink_stop()
	var f := _fx(); var m := _middle(); var g := _low(); _open(); _say("glass", 2); _say("lamp_bite", 0)
	f.throw(LampFx.GLASS, m, dir * .6, 34, 4.0, .9, .018, 4.5, g); f.throw(LampFx.SPARK, m + Vector3.UP * .3, dir * .4, 34, 3.6, 1, .004, .8, g); f.throw(LampFx.DROP, m, Vector3.ZERO, 18, 1.6, 1, .004, 1.2, g)
	for p: String in ["Head", "Head_line"]: part[p].set_blend_shape_value(1, 1.0)
	squash = maxf(squash, .45); squash_to = squash
	for p: String in ["Head", "Head_line"]: part[p].set_blend_shape_value(0, squash)
	_knock(dir, 2.0); nv += global_basis.inverse() * dir * 1.6; _fall(dir); part.Frayed.visible = true; part.Frayed.position = TIP; part.Cable.visible = false
	state = "torn"; go_dark("broken")

func _fall(dir: Vector3) -> void:
	loose = RigidBody3D.new(); loose.mass = 7; loose.collision_layer = 0; loose.collision_mask = 1; loose.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_ON; loose.angular_damp = .7
	var c := CollisionShape3D.new(); c.shape = CylinderShape3D.new(); c.shape.radius = .32; c.shape.height = .36; loose.add_child(c)
	var t: Transform3D = part.Head.global_transform; loose.top_level = true; add_child(loose); loose.global_transform = Transform3D(t.basis.orthonormalized(), t * Vector3(0, -.30, 0)); loose.reset_physics_interpolation()
	part.Head.reparent(loose); part.Head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	loose.linear_velocity = dir * 3.4 + Vector3.UP * .8; loose.angular_velocity = Vector3(dir.z, .3, -dir.x) * 7
	loose.contact_monitor = true; loose.max_contacts_reported = 2; loose.set_meta("n", 0)
	loose.body_entered.connect(func(_b: Node) -> void:
		var i: int = loose.get_meta("n"); if i > 2: return
		loose.set_meta("n", i + 1); _say("lamp_fall", -1 - i * 6.0, .12); _fx().throw(LampFx.SPARK, loose.global_position + Vector3.DOWN * .2, Vector3.UP * .4, 9 - i * 3, 2.2, 1, .003, .4, 0.0))
	loose.sleeping_state_changed.connect(func() -> void: if loose.sleeping: loose.set_deferred("freeze", true))

func go_dark(how: String) -> void:
	if not alive: return
	alive = false; strength = 0; done_t = 0; held = false; var f := _fx(); f.end_pull()
	if state == "" or state == "hurt": state = "crushed" if how == "drunk" else "shot"
	if state == "crushed":
		snapped = true; squash_to = 1.0; whole = false; var m := _middle(); _say("lamp_pop", 1); _sag(.45); f.drain.stop()
		f.throw(LampFx.SPARK, m, Vector3(0, -.1, 0), 24, 2.8, 1, .0036, .8, _low()); f.throw(LampFx.GLASS, m, Vector3(0, -.3, 0), 8, .9, .8, .010, 3.5, _low())
		av -= (a + _sway()).limit_length(.5) * 3.4; head.position.y = TIP.y - DROP - .38
	else: _sputter(randf_range(2.5, 4.0))
	_wake(); went_dark.emit(self, how)

## Now and then the torn wires spit, if somebody is there to see it.
func _sputter(wait: float) -> void:
	get_tree().create_timer(wait, false).timeout.connect(func() -> void:
		var c := get_viewport().get_camera_3d(); var p: Vector3 = to_global(TIP + Vector3.DOWN * .22) if state == "torn" else part.Head.global_transform * Vector3(0, -.34, 0)
		if c and c.global_position.distance_to(p) < 18:
			_fx().throw(LampFx.SPARK, p, Vector3.DOWN * .2, 9, 1.9, .9, .003, .6, _low()); fill.light_color = Color("a8c0ff"); fill.light_energy = 1.6; fill.omni_range = 3.5; fill.position = to_local(p); fill.visible = true
			if is_instance_valid(Fx.me): Fx.play("lamp_zap", p, -13, .2)
			get_tree().create_timer(.07, false).timeout.connect(func() -> void: fill.visible = false)
		_sputter(randf_range(5, 14)))
