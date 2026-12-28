class_name Player extends CharacterBody3D
## Mara. Gun in the hands, Clasp and Fan over the shoulders, all usable at once.
const GEAR := preload("res://assets/gear.glb")
# ---- tuning
const WALK := 3.9
const RUN := 5.6
const SNEAK := 2.1
const HEAL := 7.0                   # health per second in the dark
const REACH := 6.0                  # the Clasp in the light, and in the dark
const REACH_DARK := 8.5
const CLASP_REST := 1.5             # pause after a throw
const WIND := .13                   # the claw draws back this long before a throw
const COIL := .07                   # and before it strikes
const HOLD_TIME := 6.0              # the Clasp throws him by itself after this
const THROW := 12.5
const SLASH := 50.0
const SHOT := 28.0
const NOISE := 17.0                 # metres at which a shot is heard
var game: Game; var cam := Camera3D.new(); var limbs := Limbs.new(); var yaw := 0.0; var pitch := 0.0; var hp := 100.0; var gloam := 20.0; var ammo := 6; var light := 0.0; var noise := 0.0
var crouch := false; var height := 1.66; var sens := 1.0; var bob := 0.0; var gun := Node3D.new(); var drum: Node3D; var hammer: Node3D; var rec := Vector3.ZERO; var rec_v := Vector3.ZERO; var kick := 0.0; var kick_v := 0.0; var sway := Vector2.ZERO; var shot_cd := 0.0; var reload := 0.0; var drum_a := 0.0; var aim := 0.0
var holding: Node = null; var hold_t := 0.0; var reach: Node = null; var reach_t := 0.0; var throw_t := 0.0; var slash_t := -1.0; var slash_dir := 1.0; var slash_hit := false; var cracked := 0.0; var drinking: Lamp = null; var hurt_t := 0.0; var hurt_from := Vector3.ZERO; var shape := CollisionShape3D.new(); var dip := 0.0; var was_floor := true; var rays := 0.0; var fall_v := 0.0
var flare := 0.0                    # seconds during which your own muzzle flash gives you away
var ray := PhysicsRayQueryParameters3D.new()
var hush := 0.0                     # seconds spent quietly in the dark
var dip_v := 0.0
var lean := Vector3.ZERO            # extra turn of the view: up/down, sideways, tilt. A spring: one soft give, never a shake
var lean_v := Vector3.ZERO
var lean_to := Vector3.ZERO         # where it rests: a heavy man in the claw pulls you a little to the left
var sway_v := Vector2.ZERO
var look_was := Vector2.ZERO
var running := 0.0
var wind := 0.0                     # drawing back before a throw
var since := 9.0                    # seconds since the last slash
var hand_l: Node3D
var step_y := 0.0
var stride := 0.0
var low := false
var wedged := 0.0
var dash := false
var clasp_cd := 0.0
var missed := false
var target: Node = null               # what the Clasp would take now
var did := {"grab": 0, "throw": 0, "drink": 0, "blast": 0}
var gone := 0.0
var bot := {}  # filled only by the automatic player; never touches the real mouse

func _ready() -> void:
	collision_layer = 8
	collision_mask = 1 | 4
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = .34
	shape.shape.height = 1.75
	shape.position.y = .88
	add_child(shape)
	floor_snap_length = .3
	floor_max_angle = deg_to_rad(62)          # lets the round foot of the capsule roll over the kerb
	cam.fov = 74
	cam.near = .04
	cam.far = 160
	cam.top_level = true
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # placed every drawn frame
	add_child(cam)
	cam.current = true
	limbs.cam = cam
	add_child(limbs)
	cam.add_child(gun)
	for n in ["Gun", "HandR", "HandL"]:
		gun.add_child(Mats.pick(GEAR, n, 4))
	hand_l = gun.get_node("HandL")
	drum = Mats.pick(GEAR, "Drum", 4)
	drum.position = Vector3(0, .012, -.045)
	gun.add_child(drum)
	hammer = Mats.pick(GEAR, "Hammer", 4)
	hammer.position = Vector3(0, .03, .062)
	gun.add_child(hammer)
	for m: MeshInstance3D in gun.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_place_cam()
	limbs.snap()

func eye() -> Vector3: return global_position + Vector3(0, height, 0)

func ahead() -> Vector3: return -cam.global_basis.z

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and hp > 0:
		var k := .0019 * sens * lerpf(1, .6, aim)
		yaw -= e.relative.x * k
		pitch = clampf(pitch - e.relative.y * k, -1.45, 1.45)

func act(n: String) -> bool:
	return bot.get(n, false) if game.auto else Input.is_action_just_pressed(n)

func down(n: String) -> bool:
	return bot.get(n, false) if game.auto else Input.is_action_pressed(n)

func _physics_process(d: float) -> void:
	if game.over:
		velocity = Vector3.ZERO
		return
	var mv: Vector2 = Input.get_vector("left", "right", "forward", "back") if not game.auto else bot.get("move", Vector2.ZERO)
	if game.pad and not game.auto:            # thumbs are busy: on the controller both are a tap
		if act("crouch"): crouch = not crouch
		if act("run"):
			dash = true
			crouch = false
		dash = dash and mv.y < -.3 and not crouch
	else:
		crouch = down("crouch")
		dash = down("run") and mv.y < -.3 and not crouch
	var run := dash
	var top := SNEAK if crouch else (RUN if run else WALK)
	var w := Basis(Vector3.UP, yaw) * Vector3(mv.x, 0, mv.y) * top
	var h := Vector3(velocity.x, 0, velocity.z)
	h = h.move_toward(w, (30 if w.length() > .1 else 26) * d if is_on_floor() else 9 * d)
	velocity = Vector3(h.x, velocity.y, h.z)
	if is_on_floor():
		if act("jump"): velocity.y = 5.2
	else: velocity.y -= 16 * d
	fall_v = velocity.y
	move_and_slide()
	if is_on_floor() and not was_floor:
		dip_v += clampf(-fall_v * .62, .7, 5)
		limbs.jolt(Vector3(0, fall_v * .30, 0))
		Fx.ui("step0", -10)
	was_floor = is_on_floor()
	var s := Vector3(velocity.x, 0, velocity.z).length()
	noise = lerpf(noise, 0.0 if crouch else s / 5.0, 1 - exp(-8 * d))
	if s > .5: game.shove_props(global_position, .34, Vector3(velocity.x, 0, velocity.z))
	rays -= d
	if rays <= 0:
		rays = .1
		light = game.light_at(global_position + Vector3(0, 1.1, 0))
		target = _pick(REACH_DARK if light < .2 else REACH) if holding == null and cracked <= 0 and hp > 0 else null
	flare = maxf(0, flare - d)
	hush = hush + d if light < .16 and flare <= 0 else 0.0
	if hush > 1.0 and hp > 0 and hp < 100: hp = minf(100, hp + HEAL * d)
	if crouch != low:                         # only when it changes: a new shape is work for the physics
		low = crouch
		shape.shape.height = 1.2 if low else 1.75
		shape.position.y = .605 if low else .88
	# never leave anyone wedged: pushing hard and not moving at all for a moment lifts you a finger's width
	wedged = wedged + d if w.length() > 1 and s < .02 and is_on_floor() else 0.0
	if wedged > .35:
		wedged = 0
		if not is_on_wall() or get_wall_normal().dot(w.normalized()) > -.7: global_position.y += .03

func _place_cam() -> void:
	cam.global_position = eye()
	cam.rotation = Vector3(pitch, yaw, 0)

## Damped springs in small exact steps: the same at any frame rate.
func _springs(d: float, turn: Vector2) -> void:
	var n := ceili(d * 240 - .01)
	var h := d / n
	for i in n:
		kick_v += (-kick * 170 - kick_v * 19) * h
		kick += kick_v * h
		rec_v += (-rec * 190 - rec_v * 17) * h
		rec += rec_v * h
		dip_v += (-dip * 200 - dip_v * 22) * h
		dip += dip_v * h
		lean_v += ((lean_to - lean) * 90 - lean_v * 13) * h
		lean += lean_v * h
		sway_v += ((turn - sway) * 170 - sway_v * 18) * h
		sway += sway_v * h

func _process(d: float) -> void:
	if game.over and hp > 0: return
	d = minf(d, .05)
	if d <= 0: return
	var up := hp > 0
	var free := lerpf(1, .55, aim)
	if up and not game.auto:
		var st := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		var g := st.length()
		var c := g * lerpf(.35, 1.0, g)          # fine near the middle, quick at the edge
		yaw -= st.x * c * 3.6 * sens * d * free
		pitch = clampf(pitch - st.y * c * 2.4 * sens * d * free, -1.45, 1.45)
	if up: _hands(d)
	# ---- eyes
	var flat := Vector3(velocity.x, 0, velocity.z)
	var s := flat.length()
	var ground := is_on_floor()
	running = lerpf(running, 1.0 if dash and s > 4.2 and ground and shot_cd < -.35 and reload <= 0 else 0.0, 1 - exp(-7 * d))
	stride = lerpf(stride, clampf(s / 5, 0, 1) if ground else 0.0, 1 - exp(-10 * d))
	# one step is half a round of bob: the foot lands when it passes a multiple of PI, and there the view is lowest
	if ground:
		var was := floori(bob / PI)
		bob += s * d * PI / (2.1 if dash else 1.5)
		if floori(bob / PI) != was: Fx.ui("step%d" % (randi() % 4), -22 if crouch else -13 if not dash else -9)
	height = lerpf(height, (1.05 if crouch else 1.66) if up else .35, 1 - exp(-(11 if up else 5) * d))
	var turn := Vector2(look_was.x - yaw, look_was.y - pitch) / d       # how fast you look round: the gun trails behind
	look_was = Vector2(yaw, pitch)
	lean_to = Vector3(-.006, 0, .016) * smoothstep(0, .5, hold_t) if holding is Clockman else Vector3.ZERO
	_springs(d, (turn * .013).limit_length(.045))
	# between two physics steps, so walking is smooth at any frame rate; the kerb is a soft rise
	var base := get_global_transform_interpolated().origin
	step_y = lerpf(step_y, base.y, 1 - exp(-(14 if is_on_floor() else 60) * d))
	base.y = step_y
	cam.rotation = Vector3(pitch + kick + lean.x, yaw + lean.y, lean.z - clampf(velocity.dot(cam.global_basis.x), -4, 4) * .0022)
	cam.global_position = base + Vector3(0, height - dip - cos(bob * 2) * .015 * stride, 0) + cam.global_basis.x * sin(bob) * .012 * stride
	var a := down("aim") and reload <= 0 and up
	aim = lerpf(aim, 1.0 if a else 0.0, 1 - exp(-14 * d))
	cam.fov = lerpf(74, 60, aim)
	# ---- limbs hang from the same back: they give with each step, a little later than the view
	var side := clampf(velocity.dot(cam.global_basis.x), -4, 4)
	limbs.gait = Vector3(sin(bob - .5) * .020 * stride - side * .012, cos(bob * 2 - 1.1) * .018 * stride + running * .03, running * .10)
	# ---- gun
	var p := Vector3(.20, -.185, -.42).lerp(Vector3(0, -.090, -.36), aim)
	var am := stride * (1 - aim * .8)
	gone = lerpf(gone, 0.0 if up else 1.0, 1 - exp(-5 * d))
	# reload: tip and open, a short knock when the drum drops in, back up with a flick
	var q := clampf(1 - reload / 1.1, 0, 1) if reload > 0 else 1.0
	var tilt := smoothstep(0, .26, q) * (1 - smoothstep(.70, 1.0, q)) if reload > 0 else 0.0
	var away := smoothstep(.08, .30, q) * (1 - smoothstep(.42, .60, q)) if reload > 0 else 0.0
	var breath := sin(limbs.t * 1.3)
	var run := running * (1 - aim)
	gun.position = p + Vector3(-sway.x * .9 + sin(bob - .35) * .010 * am, sway.y * .8 + cos(bob * 2 - .7) * -.007 * am - tilt * .055 - dip * .35 - gone * .5 + breath * .002 - run * .035, rec.z + run * .03)
	gun.rotation = Vector3(rec.x - tilt * .42 + sway.y * 1.6 - run * .20 + breath * .003, -sway.x * 2 + .03 * (1 - aim) + run * .22 + tilt * .16, tilt * .50 - sway.x * 2.5 + rec.y + run * .12 + sin(bob - .6) * .014 * am)
	hand_l.position = Vector3(-.05, -.17, .10) * away      # the left hand fetches the shells
	hand_l.rotation = Vector3(-.5, .2, .3) * away
	drum_a = lerpf(drum_a, float(6 - ammo) * PI / 3 + (TAU if reload > 0 and q > .45 else 0.0), 1 - exp(-18 * d))
	drum.rotation.z = drum_a
	hammer.rotation.x = -.6 * clampf(shot_cd * 5, 0, 1)
	hurt_t = maxf(0, hurt_t - d * 1.6)
	if up: _limbs(d)

func rumble(weak: float, strong: float, t: float) -> void:
	if game.pad and not game.auto: Input.start_joy_vibration(0, weak, strong, t)

func _clear_line(a: Vector3, b: Vector3) -> Dictionary:
	ray.from = a
	ray.to = b
	ray.collision_mask = 1
	return get_world_3d().direct_space_state.intersect_ray(ray)


# ---------------------------------------------------------------- gun
func _hands(d: float) -> void:
	shot_cd -= d
	if reload > 0:
		var before := reload
		reload -= d
		if before > .52 and reload <= .52: rec_v += Vector3(1.3, .5, .25)     # the drum knocks home
		if reload <= 0:
			ammo = 6
	if act("shoot") and reload <= 0 and shot_cd <= 0:
		if ammo <= 0:
			Fx.ui("dry", -6)
			_reload()
		else: shoot()
	if act("reload") and ammo < 6 and reload <= 0: _reload()

func _reload() -> void:
	reload = 1.1
	Fx.ui("reload", -5)

func shoot() -> void:
	ammo -= 1
	shot_cd = .26
	Fx.ui("shot%d" % (randi() % 2), -4)
	kick_v += .75
	rec_v += Vector3(5.6, randf_range(-.9, .5), 1.9)
	limbs.jolt(Vector3(0, .12, .30))
	flare = .7
	rumble(.3, .7, .09)
	game.on_noise(global_position, NOISE)
	var from := cam.global_position
	var dir := ahead()
	var muz := gun.to_global(Vector3(0, .026, -.36))
	var end := from + dir * 70
	var q := PhysicsRayQueryParameters3D.create(from, end, 1 | 2 | 4 | 16 | 32)
	q.exclude = [get_rid()]
	q.collide_with_areas = true
	if holding is Clockman:
		q.exclude = [get_rid(), holding.get_rid()]
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var assist: Clockman = holding if holding is Clockman and dir.angle_to((holding.middle() - from).normalized()) < .22 else null
	if assist:
		end = assist.middle()
		assist.hurt(SHOT, dir, end, "held")
		game.mark(assist.hp <= 0)
		if assist.hp <= 0:
			holding = null
	elif h:
		end = h.position
		var c: Object = h.collider
		if c is Clockman:
			var hd: bool = end.distance_to(c.head_pos()) < .24 or _near_ray(from, dir, c.head_pos()) < .17
			c.hurt(100 if hd else SHOT, dir, end, "head" if hd else "gun")
			game.mark(c.hp <= 0)
		elif c is Prop:
			c.shot(end, dir)
			Fx.burst(end, h.normal, 4, Color("aebbd8"), 3)
		elif c is PhysicalBone3D: c.apply_central_impulse(dir * 22)
		elif c.has_meta("lamp"): c.get_meta("lamp").hit(dir)
		else: Fx.burst(end, h.normal, 7, Color("93a4cc"), 3.5, .8, .4)
	Fx.tracer(muz, end, true)
	Fx.light(muz, Color("a8c4ff"), 3.0, 7)
	Fx.burst(muz, dir, 3, Color("d8e6ff"), 5, .6, .1)

func _near_ray(o: Vector3, v: Vector3, p: Vector3) -> float:
	return (p - o - v * (p - o).dot(v)).length()


# ---------------------------------------------------------------- limbs
func _limbs(d: float) -> void:
	limbs.lit = gloam / 100.0
	cracked -= d
	clasp_cd -= d
	var dark := light < .2
	var far := REACH_DARK if dark else REACH
	if act("clasp") and cracked <= 0 and (holding or clasp_cd <= 0):
		if holding:
			if wind <= 0: wind = WIND
		elif reach == null and drinking == null:
			reach = _pick(far)
			reach_t = 0.0
			Fx.ui("grab" if reach else "slash", -7 if reach else -16)
			if reach == null:
				throw_t = .40
				missed = true
	if act("fan") and slash_t < 0 and cracked <= 0:
		slash_t = 0
		slash_hit = false
		slash_dir = -slash_dir if since < .4 else 1.0      # first from right to left; a quick second one comes back
		Fx.ui("slash", -5)
	if act("blast") and cracked <= 0 and gloam >= 25: blast()
	limbs.close_want = .25
	limbs.aim[0] = null
	if reach != null:
		if not is_instance_valid(reach) or (reach is Clockman and not reach.alive()):
			reach = null
			limbs.want[0] = null
		else:
			reach_t += d
			var p := _point(reach)
			var gap: float = limbs.tip[0].distance_to(p)
			limbs.size = _size(reach)
			limbs.close_want = -.12                       # fingers spread wide
			if reach_t < COIL:                            # draws back first
				limbs.want[0] = cam.global_transform * Vector3(-1.02, .46, -.98)
				limbs.pull[0] = 24.0
				limbs.carry[0] = Vector2(1, 1)
			else:                                         # then strikes, in a flat arc from above
				limbs.want[0] = p + Vector3.UP * .22 * clampf((gap - .5) * .5, 0, 1)
				limbs.pull[0] = 34.0
				limbs.carry[0] = Vector2.ZERO
			if reach_t > COIL and gap < .35 or reach_t > .3 + COIL:
				if reach is Clockman:
					holding = reach
					did.grab += 1
					limbs.vel[0] *= .1                # his weight stops the claw dead before it pulls
					holding.grab(limbs.tip[0] + limbs.dirs[0] * .16)
					wind = 0
					lean_v += Vector3(-.10, -.05, .16)        # his weight comes onto your back
					rumble(.5, .3, .15)
					game.whisper("ours.", .25)
				elif reach is Lamp:
					drinking = reach
					hold_t = 0
					Fx.ui("drink", -4)
				else:
					holding = reach
					holding.take()
					wind = 0
					limbs.vel[0] *= .3
				reach = null
				hold_t = 0
	elif drinking != null:
		hold_t += d
		limbs.want[0] = drinking.head.global_position + Vector3(0, -.22, 0)
		limbs.close_want = .82 + sin(hold_t * 23) * .10    # it swallows
		limbs.pull[0] = 26.0
		gloam = minf(100, gloam + 62 * d)
		drinking.light.light_energy = 9.0 * (1 - hold_t / .55)
		if hold_t > .55:
			drinking.go_dark("drunk")
			did.drink += 1
			drinking = null
			limbs.want[0] = null
			if gloam >= 100:
				crack()
	elif holding != null:
		if not is_instance_valid(holding) or (holding is Clockman and not holding.alive()):
			holding = null
			limbs.want[0] = null
		else:
			hold_t += d
			limbs.close_want = 1.0
			limbs.size = _size(holding)
			var man := holding is Clockman
			# a grown man is heavy: he comes in slowly and trails a little when you turn
			limbs.pull[0] = lerpf(7.0, 15.0, smoothstep(0, .9, hold_t)) if man else 24.0
			limbs.carry[0] = Vector2(1, .55 if man else .8)
			var hp3 := cam.global_position + Basis(Vector3.UP, yaw) * (Basis(Vector3.RIGHT, pitch * .6) * (Vector3(-.78, .16, -1.95) if man else Vector3(-.64, -.03, -1.27)))
			if man:
				hp3.y = maxf(hp3.y, global_position.y + 1.72)
				hp3 += cam.global_basis * Vector3(sin(holding.struggle) * .012, sin(holding.struggle * .83) * .014, 0)   # he fights it
			else: hp3.y -= .10 * exp(-hold_t * 5) + minf(holding.mass, 9) * .008      # things sag by their weight
			if wind > 0:                                  # drawn back over the shoulder before it flies
				hp3 += cam.global_basis * Vector3(-.24, .16, .55)
				limbs.pull[0] = 21.0
			hp3 = _clear(hp3)
			limbs.want[0] = hp3
			if man: holding.grip = limbs.tip[0] + limbs.dirs[0] * .16
			else:
				holding.linear_velocity = (limbs.tip[0] + limbs.dirs[0] * (.10 + holding.wide * .95) - holding.global_position) * 22
				holding.angular_velocity *= .92
			if wind > 0:
				wind -= d
				if wind <= 0: _throw()
			elif man and hold_t > HOLD_TIME: wind = WIND
	elif throw_t > 0:
		throw_t -= d
		limbs.carry[0] = Vector2(1, 1)
		if missed:                                        # snaps at nothing
			if throw_t > .33:
				limbs.want[0] = cam.global_transform * Vector3(-1.02, .46, -.98)
				limbs.pull[0] = 24.0
			else:
				limbs.want[0] = cam.global_transform * Vector3(-.42, .02 + throw_t * .5, -2.3)
				limbs.pull[0] = 26.0
			limbs.size = .06
			limbs.close_want = -.12 if throw_t > .17 else 1.0
		else:                                             # follows through past the point where it let go, and sinks
			limbs.want[0] = cam.global_transform * Vector3(-.50, .34 - (.36 - throw_t) * 1.1, -1.95)
			limbs.pull[0] = 17.0
			limbs.close_want = -.10
		if throw_t <= 0:
			missed = false
			limbs.want[0] = null
	else: limbs.want[0] = null
	_slash(d)

func _clear(p: Vector3) -> Vector3:
	var o := cam.global_position
	var h := _clear_line(o, p + (p - o).normalized() * .45)
	return p if h.is_empty() else o + (p - o).normalized() * maxf(.7, o.distance_to(h.position) - .45)

func _point(n: Node) -> Vector3:
	return n.middle() + Vector3.UP * .2 if n is Clockman else (n.head.global_position + Vector3(0, -.2, 0) if n is Lamp else n.global_position)

func _pick(far: float) -> Node:
	var best: Node = null
	var score := 1.0
	var all: Array = game.men + game.street.lamps + game.props
	for n: Node in all:
		if n is Lamp and not n.alive or n is Prop and n.kind == "Plank":
			continue
		var p := _point(n)
		var v := p - cam.global_position
		var L := v.length()
		if L > (far + 1.5 if n is Lamp else far):
			continue
		var a := v.angle_to(ahead())
		var lim := (.42 if L < 3 else .24) if n is Clockman else .15
		if a > lim: continue
		var s := a / lim + L * .03 + (0.0 if n is Clockman else .25)
		if s < score and _clear_line(cam.global_position, p).is_empty():
			score = s
			best = n
	return best

## Something broke in the claw or on the way to it: nothing may keep pointing at it.
func lost(n: Node) -> void:
	if holding == n: holding = null
	if reach == n: reach = null
	if target == n: target = null

func _throw() -> void:
	var dir := (ahead() + Vector3.UP * .10).normalized()
	Fx.ui("throw", -3)
	lean_v += Vector3(-.16, -.10, -.22)
	wind = 0
	missed = false
	if holding is Clockman:
		did.throw += 1
		holding.release(dir * THROW)
		game.mark(true)
	else:
		holding.let_go()
		holding.hot = 1.6
		holding.linear_velocity = dir * (17 if holding.mass < 4 else 14)
		holding.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6))
	holding = null
	throw_t = .36
	clasp_cd = CLASP_REST
	rumble(.6, .6, .12)

func _slash(d: float) -> void:
	if slash_t < 0:
		since += d
		limbs.want[1] = null
		limbs.aim[1] = null
		limbs.spread_want = 0.0
		limbs.fan_up_want = null
		return
	slash_t += d
	var b := cam.global_basis
	# cock (.05 s), cut (.05 to .19; the tip runs a moment behind, so it meets him at .18), carry on, fold and go home
	var k := clampf((slash_t - .05) / .14, 0, 1)
	k = k * k * (3 - 2 * k)
	var on := clampf((slash_t - .23) / .27, 0, 1)
	var e1: Vector3
	var way: Vector3
	if slash_dir > 0:
		e1 = Vector3(1.06, .52, -1.12).lerp(Vector3(-.46, -.38, -1.25), k) + Vector3(.10, -.05, -.02) * sin(k * PI) + Vector3(-.16 + .50 * on, -.10, .08) * on
		way = _arc(Vector3(.62, .72, -.30), Vector3(-.12, .30, -.95), Vector3(-.88, -.05, -.48), k)
	else:
		e1 = Vector3(-.60, .16, -1.08).lerp(Vector3(.98, -.22, -1.30), k) + Vector3(0, .12, -.18) * sin(k * PI) + Vector3(.14, -.06, .10) * on
		way = _arc(Vector3(-.80, .52, -.30), Vector3(.10, .34, -.94), Vector3(.84, .06, -.54), k)
	limbs.want[1] = cam.global_transform * e1
	limbs.aim[1] = b * way
	limbs.pull[1] = 60.0 if slash_t < .22 else 22.0
	limbs.carry[1] = Vector2(1, 1)
	limbs.spread_want = 1.0 if slash_t > .03 and slash_t < .37 else 0.0
	limbs.fan_up_want = (b * Vector3(-.10 * slash_dir, .35, .95).lerp(Vector3(.50 * slash_dir, .80, .62), k)).normalized()   # tilted, so you see the glass and not its edge
	if slash_t > .18 and not slash_hit:
		slash_hit = true
		var any := false
		for e: Clockman in game.men.duplicate():
			var v := e.middle() - cam.global_position
			if not _in_arc(v): continue
			var dir := (Vector3(v.x, 0, v.z).normalized() * .8 + b.x * -.6 * slash_dir).normalized()
			var was := e == holding
			any = true
			e.hurt(200.0 if was else SLASH, dir, e.middle(), "slash" if not was else "held")
			game.mark(e.hp <= 0)
			if was:
				holding = null
				limbs.want[0] = null
		for e in game.fallen:
			var v := e.middle() - cam.global_position
			if e.st > .2 and _in_arc(v): e.shove(e.middle(), v.normalized())
		for p: Prop in game.props.duplicate():
			var v := p.global_position - cam.global_position
			if p == holding or v.length() > 2.8 or v.normalized().dot(ahead()) < .5: continue
			if p.kind in ["Crate", "Bottle"]:
				p.smash(v.normalized())
				any = true
			else: p.push((v.normalized() + Vector3.UP * .3) * p.mass * 6)
		for l in game.street.lamps:
			if l.alive and l.head.global_position.distance_to(cam.global_position) < 2.9:
				l.smash(ahead())
		if any:
			Fx.ui("hit", -5)
			lean_v += Vector3(.03, .10 * slash_dir, .14 * slash_dir)      # the view gives along with the blow
			game.hitstop(.045)
	if slash_t > .50:
		slash_t = -1
		since = 0

static func _arc(a: Vector3, b: Vector3, c: Vector3, k: float) -> Vector3:
	return (a.lerp(b, k).lerp(b.lerp(c, k), k)).normalized()

## Half the width of what the claw has to close on.
func _size(n: Node) -> float: return .19 if n is Clockman else .12 if n is Lamp else n.wide

## Within reach of the open Fan, in front of you.
func _in_arc(v: Vector3) -> bool:
	v.y = 0
	var l := v.length()
	return l < 3.1 and (l < .8 or v.dot(Basis(Vector3.UP, yaw) * Vector3.FORWARD) > .45 * l)

func blast() -> void:
	did.blast += 1
	var pw := gloam / 100.0
	gloam = 0
	Fx.ui("blast", -1)
	lean_v += Vector3(.35, 0, 0)
	limbs.jolt(Vector3(0, .5, 1.6))
	Fx.light(cam.global_position + ahead() * .8, Color("8fb0ff"), 16, 18)
	game.flash_screen(.75 * pw + .2)
	flare = 1.5
	rumble(1, 1, .3)
	for e in game.men:
		if e.middle().distance_to(cam.global_position) < 6 + 7 * pw and e != holding:
			e.stun(1.6 + 1.6 * pw)

func crack() -> void:
	cracked = 3.0
	limbs.crack = 3.0
	gloam = 45
	Fx.ui("crack", -2)
	game.whisper("too much. too bright.")
	if holding:
		_throw()

func hurt(n: float, from: Vector3) -> void:
	if hp <= 0 or game.over: return
	hp -= n
	game.taken += n
	hush = 0
	rumble(.4, .8, .15)
	hurt_t = 1
	hurt_from = from
	var at := cam.global_basis.inverse() * (from - cam.global_position).normalized()
	lean_v += Vector3(-.22, .10 * at.x, .30 * at.x)      # thrown away from where it came from
	rec_v += Vector3(-1.4, .8 * at.x, .5)
	limbs.jolt(Vector3(-at.x, -.5, -at.z) * .8)
	Fx.ui("hurt", -7)
	if hp <= 0:
		hp = 0
		if holding:
			_throw()
	if hp <= 0: game.lose()
