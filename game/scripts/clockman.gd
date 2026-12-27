class_name Clockman extends CharacterBody3D
## Noonday's standard gunman: walks a round, gets suspicious, warns the others, then comes to you.
enum S { PATROL, SUSPECT, FIGHT, STRIKE, STUN, HELD, DEAD }
const MODEL := preload("res://assets/clockman.glb")
var state := S.PATROL; var hp := 100.0; var body := Body.new(); var model: Node3D; var sk: Skeleton3D; var player: Player; var game: Game
var route: Array[Vector3] = []; var leg := 0; var wait := 0.0; var yaw := 0.0; var seen := 0.0; var last := Vector3.ZERO; var look := Vector3.ZERO
var phase := randf(); var spd := 0.0; var vloc := Vector3.ZERO; var st := 0.0; var burst := 0; var cool := 1.5; var aiming := 0.0; var path := PackedVector3Array(); var pt := 0.0; var strafe := 1.0
var step_side := 0; var alert_in := -1.0; var hang := Vector3.ZERO; var hang_v := Vector3.ZERO; var grip := Vector3.ZERO; var grip_last := Vector3.ZERO; var grip_v := Vector3.ZERO; var struggle := 0.0
var sim: PhysicalBoneSimulator3D; var bones := {}; var thrown := 0.0; var lens := 0.0; var shape := CollisionShape3D.new(); var ember := false; var dial_broken := false; var fallen := 0.0
var meshes: Array[MeshInstance3D] = []; var flash := 0.0; var muzzle := Vector3.ZERO
func _ready() -> void:
	add_to_group("enemies"); collision_layer = 4; collision_mask = 1 | 4 | 8
	shape.shape = CapsuleShape3D.new(); shape.shape.radius = .30; shape.shape.height = 1.85; shape.position.y = .93; add_child(shape)
	model = MODEL.instantiate(); add_child(model); Mats.apply(model); sk = model.find_children("*", "Skeleton3D", true, false)[0]; body.setup(sk)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false): meshes.append(m); m.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 7, 6))
	rotation.y = 0; _ragdoll_setup(); velocity = Vector3.ZERO
func alive() -> bool: return state != S.DEAD
func middle() -> Vector3:
	if state == S.DEAD and bones.has("chest"): return bones.chest.global_position
	return model.global_transform * (Vector3(0, 1.25, 0) + body.hip)
func head_pos() -> Vector3: return sk.global_transform * sk.get_bone_global_pose(body.id.head) * Vector3(0, .14, 0)
func forward() -> Vector3: return Vector3(-sin(yaw), 0, -cos(yaw))
# ---------------------------------------------------------------- mind
func _physics_process(d: float) -> void:
	if state == S.DEAD: _dead(d); return
	if state == S.HELD: _held(d); return
	st += d; cool -= d; flash = maxf(0, flash - d * 7)
	if alert_in > 0: alert_in -= d; if alert_in <= 0: alert(false)
	_senses(d); var mv := Vector3.ZERO; var face := yaw; var top := 1.25
	match state:
		S.PATROL:
			if wait > 0:
				wait -= d; face = yaw + sin(st * .9) * .012
			elif route.size() > 0:
				var to := route[leg] - global_position; to.y = 0
				if to.length() < .4: leg = (leg + 1) % route.size(); wait = randf_range(1.2, 3.0)
				else: mv = _go(route[leg]); face = atan2(-mv.x, -mv.z)
		S.SUSPECT:
			var to := look - global_position; face = atan2(-to.x, -to.z)
			if st > 1.6 and to.length() > 2.5: mv = _go(look) * .8
			if st > 8 or (st > 3 and to.length() < 2.5): state = S.PATROL; st = 0; wait = 1.0; seen = 0
		S.FIGHT:
			top = 3.1; var to := player.global_position - global_position; to.y = 0; var dist := to.length(); face = atan2(-to.x, -to.z)
			var los := _sees(); if los: last = player.global_position
			var tok: bool = game.may_press(self)
			if aiming > 0:
				aiming -= d; lens = 1.0 - aiming / .55
				if dist > 3 and tok: mv = to.normalized() * .35
				if aiming <= 0: burst = 3; cool = 0
			elif burst > 0:
				if cool <= 0: _fire(); burst -= 1; cool = .13 if burst > 0 else randf_range(1.5, 2.6)
				lens = 1.0
			else:
				lens = 0
				var near := 1.5 if tok else 5.0
				if not los: mv = _go(last)
				elif dist > near: mv = _go(player.global_position); if dist < 8: mv = (mv + to.normalized().rotated(Vector3.UP, PI / 2) * strafe * .45).normalized()
				elif dist < near - .6 and not tok: mv = -to.normalized() * .5 + to.normalized().rotated(Vector3.UP, PI / 2) * strafe * .5
				if randf() < d * .5: strafe = -strafe
				if los and dist < 2.0 and tok and player.hp > 0: state = S.STRIKE; st = 0; Fx.play("notice", global_position, -10)
				elif los and cool <= 0 and dist > 2.6 and dist < 24 and game.may_shoot(self): aiming = .55; Fx.play("charge", middle(), -8)
				elif cool <= 0: cool = .4
			if dist > 9: top = 3.7
		S.STRIKE:
			var to := player.global_position - global_position; to.y = 0
			if st < .42: face = atan2(-to.x, -to.z); mv = to.normalized() * (.35 if to.length() > 1.3 else 0.0)
			elif st < .56: mv = forward() * 1.0; top = 4.0
			if st > .50 and st - d <= .50 and to.length() < 2.15 and to.normalized().dot(forward()) > .5: player.hurt(17, global_position); Fx.play("hit", player.global_position, -2)
			if st > 1.05: state = S.FIGHT; st = 0; cool = maxf(cool, .7)
		S.STUN:
			if st > fallen: state = S.FIGHT; st = 0; cool = 1.0
	yaw = lerp_angle(yaw, face, 1 - exp(-7 * d))
	var want := mv.limit_length(1) * top
	for o: Clockman in get_tree().get_nodes_in_group("enemies"):
		if o != self and o.alive(): var v := global_position - o.global_position; v.y = 0; if v.length() < 1.5 and v.length() > .01: want += v.normalized() * (1.5 - v.length()) * 2
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(want, 9 * d)
	velocity = Vector3(hv.x, velocity.y - 18 * d if not is_on_floor() else -.5, hv.z); move_and_slide()
	_pose(d)
func _go(p: Vector3) -> Vector3:
	pt -= get_physics_process_delta_time()
	if pt <= 0 or path.is_empty():
		pt = .35; path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, p, true)
	while path.size() > 0 and Vector2(path[0].x - global_position.x, path[0].z - global_position.z).length() < .45: path.remove_at(0)
	var t := path[0] if path.size() > 0 else p; var v := t - global_position; v.y = 0; return v.normalized()
func _sees() -> bool:
	var q := PhysicsRayQueryParameters3D.create(head_pos(), player.eye(), 1); return get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _senses(d: float) -> void:
	if state >= S.FIGHT or player.hp <= 0: return
	var to := player.eye() - head_pos(); var dist := to.length(); var rate := -.18
	if dist < 26 and to.normalized().dot(forward()) > .45 and _sees():
		rate = lerpf(.16, 1.5, player.light) * clampf(1.35 - dist / 26, .2, 1.3) * (.5 if player.crouch else 1.0)
		if dist < 3.5: rate = 3.0
	elif dist < 5 and player.noise > .5: rate = .7
	seen = clampf(seen + rate * d, 0, 1)
	if seen > .35 and state == S.PATROL: suspect(player.global_position)
	if state == S.SUSPECT and rate > 0: look = player.global_position
	if seen >= 1: alert(true)
func suspect(p: Vector3) -> void:
	if state == S.PATROL: state = S.SUSPECT; st = 0; look = p; Fx.play("notice", head_pos(), -4)
func alert(first: bool) -> void:
	if state >= S.FIGHT: return
	state = S.FIGHT; st = 0; seen = 1; last = player.global_position; cool = randf_range(.7, 1.6)
	if first: Fx.play("alert", head_pos(), -5); game.on_alert(self)
func _fire() -> void:
	var from := muzzle; var dist := from.distance_to(player.eye()); var dark := player.light < .2
	var to := (player.eye() + Vector3(0, -.25, 0) - from).normalized()
	var sp := (.030 if not dark else .075) + (.02 if player.velocity.length() > 3 else 0.0)
	to = (to + Vector3(randfn(0, sp), randfn(0, sp * .7), randfn(0, sp))).normalized()
	var q := PhysicsRayQueryParameters3D.create(from, from + to * 40, 1 | 2 | 8); var h := get_world_3d().direct_space_state.intersect_ray(q)
	var end := from + to * 40
	if h: end = h.position; if h.collider == player: player.hurt(7, global_position)
	elif h: Fx.burst(end, h.normal, 5, Color("ffca70"), 3, .6, .3); if h.collider is Prop: h.collider.shot(end, to)
	Fx.tracer(from, end, false); Fx.light(from, Color("ffb050"), 4, 6); Fx.play("eshot", from, -3 - dist * .1); Fx.burst(from, to, 3, Color("ffe0a0"), 4, .7, .12)
	body.impulse(Vector3(2.2, 0, 0), -(model.global_basis.inverse() * to) * .6)
# ---------------------------------------------------------------- being hit
func hurt(dmg: float, dir: Vector3, at: Vector3, how: String) -> void:
	if state == S.DEAD: return
	hp -= dmg; flash = .55; aiming = 0; burst = 0; lens = 0
	var l := model.global_basis.inverse() * dir
	body.impulse(Vector3(-l.z * 7, l.x * 5, -l.x * 5) * (1.6 if how != "gun" else 1.0), Vector3(l.x, -.15, l.z) * (2.6 if how != "gun" else 1.3))
	velocity += Vector3(dir.x, 0, dir.z) * (5.5 if how == "slash" else 2.0 if how == "gun" else 4.0)
	Fx.burst(at, -dir, 7, Color("ffb648") if how != "head" else Color("fff0d0"), 4)
	if hp <= 0: die(dir * (5.5 if how == "slash" else 7.0 if how == "prop" else 3.8) + Vector3.UP * 1.6, how)
	elif state != S.HELD: state = S.STUN; st = 0; fallen = .75 if how != "gun" else .38; if not game.alarmed: Fx.play("alert", head_pos(), -5); game.on_alert(self)
func stun(t: float) -> void:
	if state != S.DEAD and state != S.HELD: state = S.STUN; st = 0; fallen = t; aiming = 0; burst = 0; body.impulse(Vector3(6, 0, 0), Vector3(0, -.8, 1))
func grab(p: Vector3) -> void: state = S.HELD; st = 0; grip = p; grip_last = p; grip_v = velocity; lens = 0; aiming = 0; burst = 0; shape.disabled = true; hang = Vector3.ZERO; game.on_alert(self)
func release(v: Vector3) -> void: die(v, "throw"); thrown = .9
# ---------------------------------------------------------------- hanging from the Clasp
func _held(d: float) -> void:
	st += d; flash = maxf(0, flash - d * 7); struggle += d * (7.5 if hp > 35 else 3.0)
	var v := (grip - grip_last) / maxf(d, .001); grip_last = grip; var acc := (v - grip_v) / maxf(d, .001); grip_v = v
	# the body is a pendulum below the claw: hang is the tilt (x, z) in radians
	var a := acc.limit_length(60); hang_v += Vector3(-a.x * .11, 0, -a.z * .11) * d * 9; hang_v += (-hang * 26 - hang_v * 3.4) * d; hang = (hang + hang_v * d).limit_length(1.1)
	var k := 1 - exp(-12 * d) if st < .35 else 1.0
	var tilt := Basis.from_euler(Vector3(hang.z, 0, -hang.x)); var B := tilt * Basis(Vector3.UP, yaw)
	model.transform = Transform3D.IDENTITY; rotation = Vector3.ZERO
	global_position = global_position.lerp(grip + Vector3.DOWN * 1.52, k); model.global_transform = Transform3D(B, grip + (global_position + Vector3.UP * 1.52 - grip) - B * Vector3(0, 1.52, 0))
	var to := player.global_position - global_position; yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1 - exp(-5 * d))
	var s := sin(struggle); var c := cos(struggle * .83); var lv := B.inverse() * hang_v; body.springs(d); body.two = lerpf(body.two, 0, 1 - exp(-14 * d)); body.knee_out = .25
	body.glide("hip", Vector3(s * .025, .0, .05), 10, d); body.glide("hip_rot", Vector3(.18 + c * .05, s * .16, s * .07), 9, d); body.glide("chest_rot", Vector3(.10 + s * .04, -s * .10, -s * .04), 9, d); body.glide("head_rot", Vector3(-.16 + c * .10, s * .3, .10), 8, d)
	body.glide("hand_l", Vector3(-.13 + s * .02, 1.60 + c * .02, -.22), 13, d); body.glide("fing_l", Vector3(.35, .9, -.1), 13, d)
	body.glide("hand_r", Vector3(.46 + c * .05, 1.02 + s * .10, -.05 + c * .14), 7, d); body.glide("gun_dir", Vector3(.2 + s * .2, -1, -.25 + c * .25), 8, d); body.glide("gun_top", Vector3(0, -.2, -1), 8, d)
	for i in 2:
		var q := struggle * .9 + i * PI; body.foot[i] = body.foot[i].lerp(Vector3((-.13 if i == 0 else .13) - lv.x * .05, .06 + maxf(0, sin(q)) * .20, .06 + sin(q + .9) * .22 - lv.z * .06), 1 - exp(-9 * d)); body.foot_pitch[i] = lerpf(body.foot_pitch[i], -.65 + sin(q) * .2, 1 - exp(-9 * d))
	body.apply(); _shade()
# ---------------------------------------------------------------- pose while on his feet
func _pose(d: float) -> void:
	model.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO); var inv := model.global_basis.inverse()
	var v := inv * Vector3(velocity.x, 0, velocity.z); vloc = vloc.lerp(v, 1 - exp(-12 * d)); spd = vloc.length()
	var stance := lerpf(.62, .46, clampf((spd - 1) / 2.6, 0, 1)); var T := lerpf(1.08, .66, clampf(spd / 3.6, 0, 1)); var before := phase; phase = fmod(phase + d / T * clampf(spd / .5, 0, 1), 1.0)
	var f := vloc / maxf(spd, .01); var half := spd * stance * T * .5; var run := clampf((spd - 1.4) / 2, 0, 1)
	for i in 2:
		var p := fmod(phase + i * .5, 1.0); var along: float; var up := 0.0; var pitch := 0.0
		if p < stance: along = lerpf(half, -half, p / stance); pitch = lerpf(.22, 0, clampf(p / stance * 6, 0, 1)) - .5 * clampf((p / stance - .75) * 4, 0, 1) * clampf(spd, 0, 1)
		else:
			var q := (p - stance) / (1 - stance); var e := q * q * (3 - 2 * q); along = lerpf(-half, half, e); up = sin(q * PI) * lerpf(.09, .20, run) * clampf(spd, 0, 1); pitch = lerpf(-.7, .22, e) * clampf(spd, 0, 1)
		var bx := -.135 if i == 0 else .135; if state == S.FIGHT or state == S.STRIKE: bx *= 1.25
		var stagger := (-.12 if i == 0 else .14) * (1 - clampf(spd, 0, 1)) * (1.0 if state >= S.FIGHT else .3)
		var g := Vector3(bx, .10 + up + maxf(0, -pitch) * .09, .02 + stagger) + f * along
		body.foot[i] = body.foot[i].lerp(g, 1 - exp(-26 * d)); body.foot_pitch[i] = lerpf(body.foot_pitch[i], pitch, 1 - exp(-20 * d))
		if spd > .5 and fposmod(before + i * .5, 1.0) > fposmod(phase + i * .5, 1.0): Fx.play("step%d" % (randi() % 4), global_position, -17 + run * 4)
	var w := phase * TAU; var amp := clampf(spd, 0, 1); var br := sin(st * 1.7) * .5 + .5
	var drop := -.035 - run * .05 + cos(w * 2) * (.018 + run * .02) * amp; if state == S.FIGHT: drop -= .035
	var lean := inv * (Vector3(velocity.x, 0, velocity.z)) * -.035
	var aim := state == S.FIGHT and not path.is_empty() or state == S.FIGHT or state == S.STUN; var pit := 0.0
	if aim: var t := inv * (player.eye() - Vector3(0, .25, 0) - (global_position + Vector3.UP * 1.42)); pit = atan2(t.y, Vector2(t.x, t.z).length())
	body.springs(d); body.knee_out = .14
	body.glide("two", 1.0, 10, d); body.glide("hip", Vector3(-sin(w) * .022 * amp, drop, 0), 14, d)
	body.glide("hip_rot", Vector3(lean.z * .7 * -1 * -1, sin(w) * .10 * amp, sin(w) * .035 * amp), 12, d)
	if state == S.STRIKE:
		var a := smoothstep(0, .38, st); var b := smoothstep(.42, .52, st); var c := smoothstep(.66, 1.0, st)
		body.glide("chest_rot", Vector3(.22 * a - .55 * b + .33 * c, -.75 * a + 1.35 * b - .6 * c, 0), 30, d); body.glide("head_rot", Vector3(0, .1, 0), 12, d)
		var hw := Vector3(.30, 1.58, .06).lerp(Vector3(-.02, 1.38, -.50), b).lerp(Vector3(.15, 1.30, -.24), c); body.glide("hand_r", Vector3(.15, 1.36, -.22).lerp(hw, a), 30, d)
		body.glide("gun_dir", Vector3(-.2, .55, -.8).lerp(Vector3(-.85, .5, .35), b).lerp(Vector3(0, 0, -1), c), 26, d); body.glide("gun_top", Vector3(.2, .8, .5).lerp(Vector3(-.3, .6, -.7), b).lerp(Vector3.UP, c), 26, d); body.glide("hip", Vector3(0, -.06 * a - .07 * b + .1 * c, -.05 * b), 20, d)
	elif aim:
		var al := clampf(aiming * 4, 0, 1) if aiming > 0 else (1.0 if burst > 0 else .0); var rd := Vector3(0, sin(pit), -cos(pit))
		var ready := maxf(al, .55)
		body.glide("chest_rot", Vector3(-.13 + lean.z + pit * .4 + br * .02, -.34, lean.x), 10, d); body.glide("head_rot", Vector3(pit * .8 - .04, -.04, -.08 * ready), 10, d)
		body.glide("hand_r", Vector3(.15, lerpf(1.22, 1.375, ready) + br * .008 + sin(w * 2) * .012 * amp, -.20), 12, d); body.glide("gun_dir", (rd + Vector3(-.05, -.35 * (1 - ready), 0)).normalized(), 13, d); body.glide("gun_top", Vector3(0, 1, .05), 13, d)
	elif state == S.SUSPECT:
		body.glide("chest_rot", Vector3(-.10, -.25, 0), 7, d); body.glide("head_rot", Vector3(.0, sin(st * 1.6) * .30, .10), 6, d); body.glide("hand_r", Vector3(.17, 1.20, -.20), 8, d); body.glide("gun_dir", Vector3(-.12, -.38, -.9), 8, d); body.glide("gun_top", Vector3(0, 1, -.3), 8, d)
	else:
		body.glide("chest_rot", Vector3(-.03 + lean.z + br * .02, -sin(w) * .13 * amp, -sin(w) * .02 * amp), 9, d); body.glide("head_rot", Vector3(-.04, sin(st * .55) * .35 * (1.0 if wait > 0 else .35), 0), 5, d)
		body.glide("hand_r", Vector3(.20, 1.02 + sin(w * 2) * .012 * amp, -.17), 8, d); body.glide("gun_dir", Vector3(-.62, -.48, -.45), 8, d); body.glide("gun_top", Vector3(-.2, .5, -.8), 8, d)
	body.apply(); _shade()
	var hr := sk.global_transform * sk.get_bone_global_pose(body.id.handR); muzzle = hr.origin + model.global_basis * (body.gun_dir.normalized() * .74 + body.gun_top.normalized() * .07)
func _shade() -> void:
	for m in meshes: m.set_instance_shader_parameter("flash", flash); m.set_instance_shader_parameter("on", .25 + lens * 2.2)
# ---------------------------------------------------------------- dead weight: the engine's own physics
func _ragdoll_setup() -> void:
	sim = PhysicalBoneSimulator3D.new(); sk.add_child(sim)
	for b: Array in [["hips", .15, .10, 14.], ["chest", .17, .16, 18.], ["head", .12, .16, 5.], ["armL", .06, .28, 3.], ["armR", .06, .28, 3.], ["foreL", .05, .30, 2.5], ["foreR", .05, .30, 3.5], ["thighL", .08, .42, 7.], ["thighR", .08, .42, 7.], ["shinL", .065, .46, 5.], ["shinR", .065, .46, 5.]]:
		var p := PhysicalBone3D.new(); p.name = "P" + b[0]; p.bone_name = b[0]; var c := CollisionShape3D.new(); c.shape = CapsuleShape3D.new(); c.shape.radius = b[1]; c.shape.height = maxf(b[2] + b[1] * .6, b[1] * 2.05); p.add_child(c)
		p.body_offset = Transform3D(Basis.IDENTITY, Vector3(0, b[2] * .5, 0)); p.mass = b[3]; p.joint_offset = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, -b[2] * .5, 0))
		var n: String = b[0]
		if n != "hips":
			p.joint_type = PhysicalBone3D.JOINT_TYPE_CONE; var lim: Array = [.35, .3] if n == "chest" else [.55, .5] if n == "head" else [1.25, .5] if n.begins_with("arm") else [1.0, .2] if n.begins_with("fore") else [.85, .3] if n.begins_with("thigh") else [.8, .1]
			p.set("joint_constraints/swing_span", rad_to_deg(lim[0])); p.set("joint_constraints/twist_span", rad_to_deg(lim[1]))
		p.collision_layer = 0; p.collision_mask = 0; p.linear_damp = .15; p.angular_damp = 1.6; p.friction = .9; sim.add_child(p); bones[n] = p
func die(v: Vector3, how: String) -> void:
	if state == S.DEAD: return
	state = S.DEAD; st = 0; hp = 0; shape.set_deferred("disabled", true); collision_layer = 0; lens = -.25; flash = .5; _shade(); Fx.play("dial" if how == "head" else "hit", middle(), -3)
	if how == "head": Fx.burst(head_pos(), -v.normalized(), 22, Color("fff0d0"), 5, 1.2)
	for b: PhysicalBone3D in bones.values(): b.collision_layer = 32; b.collision_mask = 1 | 2
	sim.physical_bones_start_simulation()
	for n: String in bones: bones[n].linear_velocity = v * (1.15 if n in ["chest", "head"] else .9) + Vector3(randf_range(-.4, .4), 0, randf_range(-.4, .4)); bones[n].angular_velocity = v.cross(Vector3.UP) * (-.25)
	game.on_kill(self, how)
func shove(at: Vector3, dir: Vector3) -> void:
	var best: PhysicalBone3D = bones.chest
	for b: PhysicalBone3D in bones.values(): if b.global_position.distance_to(at) < best.global_position.distance_to(at): best = b
	best.apply_central_impulse(dir * 26)
func _dead(d: float) -> void:
	st += d; flash = maxf(0, flash - d * 5)
	if st < 1: _shade()
	if thrown > 0:
		thrown -= d; var v: Vector3 = bones.chest.linear_velocity
		for o: Clockman in get_tree().get_nodes_in_group("enemies"):
			if o != self and o.alive() and o.middle().distance_to(middle()) < 1.0: o.hurt(70, v.normalized(), o.middle(), "prop"); Fx.play("hit", middle(), 0); thrown = 0; return
		for p: Prop in get_tree().get_nodes_in_group("props"): if p.kind == "Crate" and p.global_position.distance_to(middle()) < .8: p.smash(v.normalized())
		if st > .1 and v.length() < 4: Fx.play("hit", middle(), -2); thrown = 0
	if not ember and st > .7: ember = true; game.drop_ember(middle())
