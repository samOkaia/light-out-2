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
const HOLD_TIME := 6.0              # the Clasp throws him by itself after this
const THROW := 12.5
const SLASH := 50.0
const SHOT := 28.0
const NOISE := 17.0                 # metres at which a shot is heard
var game: Game; var cam := Camera3D.new(); var limbs := Limbs.new(); var yaw := 0.0; var pitch := 0.0; var hp := 100.0; var gloam := 20.0; var ammo := 6; var light := 0.0; var noise := 0.0
var crouch := false; var height := 1.66; var sens := 1.0; var bob := 0.0; var gun := Node3D.new(); var drum: Node3D; var hammer: Node3D; var rec := Vector3.ZERO; var rec_v := Vector3.ZERO; var kick := 0.0; var kick_v := 0.0; var sway := Vector2.ZERO; var shot_cd := 0.0; var reload := 0.0; var drum_a := 0.0; var aim := 0.0
var holding: Node = null; var hold_t := 0.0; var reach: Node = null; var reach_t := 0.0; var throw_t := 0.0; var slash_t := -1.0; var slash_dir := 1.0; var slash_hit := false; var cracked := 0.0; var drinking: Lamp = null; var hurt_t := 0.0; var hurt_from := Vector3.ZERO; var stepped := 0.0; var shape := CollisionShape3D.new(); var dip := 0.0; var was_floor := true; var shake := 0.0; var rays := 0.0; var fall_v := 0.0
var flare := 0.0                    # seconds during which your own muzzle flash gives you away
var ray := PhysicsRayQueryParameters3D.new()
var hush := 0.0                     # seconds spent quietly in the dark
var step_y := 0.0
var stride := 0.0
var low := false
var wedged := 0.0
var dash := false
var clasp_cd := 0.0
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
		sway += e.relative * .00035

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
		dip = clampf(-fall_v * .02, .03, .16)
		Fx.ui("step0", -10)
	was_floor = is_on_floor()
	var s := Vector3(velocity.x, 0, velocity.z).length()
	noise = lerpf(noise, 0.0 if crouch else s / 5.0, 1 - exp(-8 * d))
	if s > .5: game.shove_props(global_position, .34, Vector3(velocity.x, 0, velocity.z))
	if is_on_floor(): stepped += s * d
	if stepped > (1.5 if not run else 2.1):
		stepped = 0
		Fx.ui("step%d" % (randi() % 4), -22 if crouch else -13 if not run else -9)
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

## A damped spring in small exact steps: the same at any frame rate.
func _springs(d: float) -> void:
	var n := ceili(d * 240)
	var h := d / n
	for i in n:
		kick_v += (-kick * 170 - kick_v * 19) * h
		kick += kick_v * h
		rec_v += (-rec * 190 - rec_v * 17) * h
		rec += rec_v * h

func _process(d: float) -> void:
	if game.over and hp > 0: return
	d = minf(d, .05)
	var up := hp > 0
	var free := lerpf(1, .55, aim)
	if up and not game.auto:
		var st := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		var g := st.length()
		var c := g * lerpf(.35, 1.0, g)          # fine near the middle, quick at the edge
		yaw -= st.x * c * 3.6 * sens * d * free
		pitch = clampf(pitch - st.y * c * 2.4 * sens * d * free, -1.45, 1.45)
		sway += st * c * d * .12
	if up: _hands(d)
	# ---- eyes
	var s := Vector3(velocity.x, 0, velocity.z).length()
	bob += s * d * (2.05 if not crouch else 2.6)
	stride = lerpf(stride, clampf(s / 5, 0, 1) if is_on_floor() else 0.0, 1 - exp(-10 * d))
	height = lerpf(height, (1.05 if crouch else 1.66) if up else .35, 1 - exp(-(11 if up else 5) * d))
	dip = lerpf(dip, 0, 1 - exp(-9 * d))
	shake = maxf(0, shake - d * 3)
	_springs(d)
	sway = sway.lerp(Vector2.ZERO, 1 - exp(-9 * d)).limit_length(.05)
	# between two physics steps, so walking is smooth at any frame rate; the kerb is a soft rise
	var base := get_global_transform_interpolated().origin
	step_y = lerpf(step_y, base.y, 1 - exp(-(14 if is_on_floor() else 60) * d))
	base.y = step_y
	cam.rotation = Vector3(pitch + kick + sin(shake * 40) * shake * .012, yaw + cos(shake * 33) * shake * .008, -clampf(velocity.dot(cam.global_basis.x), -4, 4) * .0022)
	cam.global_position = base + Vector3(0, height - dip + sin(bob * 2) * .016 * stride, 0) + cam.global_basis.x * sin(bob) * .012 * stride
	var a := down("aim") and reload <= 0 and up
	aim = lerpf(aim, 1.0 if a else 0.0, 1 - exp(-14 * d))
	cam.fov = lerpf(74, 60, aim)
	# ---- gun
	var rl := sin(clampf(1 - reload / 1.1, 0, 1) * PI) if reload > 0 else 0.0
	rl = rl * rl * (3 - 2 * rl)
	var p := Vector3(.20, -.185, -.42).lerp(Vector3(0, -.090, -.36), aim)
	var am := stride * (1 - aim * .8)
	gone = lerpf(gone, 0.0 if up else 1.0, 1 - exp(-5 * d))
	gun.position = p + Vector3(-sway.x + sin(bob) * .010 * am, sway.y - cos(bob * 2) * .005 * am - rl * .10 - dip * .3 - gone * .5 + sin(limbs.t * 1.3) * .002, rec.z)
	gun.rotation = Vector3(rec.x - rl * .75 + sway.y * 1.5, -sway.x * 2 + .03 * (1 - aim), rl * .55 - sway.x * 2.5)
	drum_a = lerpf(drum_a, float(6 - ammo) * PI / 3 + (TAU if reload > 0 else 0.0), 1 - exp(-18 * d))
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
		reload -= d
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
	rec_v += Vector3(5.6, 0, 1.9)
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
		if holding: _throw()
		elif reach == null and drinking == null:
			reach = _pick(far)
			reach_t = 0.0
			Fx.ui("grab" if reach else "slash", -7 if reach else -16)
			if reach == null:
				throw_t = .22
				limbs.want[0] = cam.global_position + ahead() * 2.4 + cam.global_basis.x * -.3
				limbs.pull[0] = 30.0
				limbs.carry[0] = Vector2(1, 1)
	if act("fan") and slash_t < 0 and cracked <= 0:
		slash_t = 0
		slash_hit = false
		slash_dir = -slash_dir
		Fx.ui("slash", -5)
	if act("blast") and cracked <= 0 and gloam >= 25: blast()
	limbs.close_want = .25
	if reach != null:
		if not is_instance_valid(reach) or (reach is Clockman and not reach.alive()):
			reach = null
			limbs.want[0] = null
		else:
			reach_t += d
			var p := _point(reach)
			limbs.want[0] = p
			limbs.pull[0] = 40.0
			limbs.carry[0] = Vector2.ZERO
			limbs.close_want = 0.0
			if limbs.tip[0].distance_to(p) < .35 or reach_t > .3:
				if reach is Clockman:
					holding = reach
					did.grab += 1
					limbs.vel[0] *= .1                # his weight stops the claw dead before it pulls
					holding.grab(limbs.tip[0] + limbs.dirs[0] * .16)
					shake = .25
					rumble(.5, .3, .15)
					game.whisper("ours.", .25)
				elif reach is Lamp:
					drinking = reach
					hold_t = 0
					Fx.ui("drink", -4)
				else:
					holding = reach
					holding.take()
				reach = null
				hold_t = 0
	elif drinking != null:
		hold_t += d
		limbs.want[0] = drinking.head.global_position + Vector3(0, -.22, 0)
		limbs.close_want = .8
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
			var man := holding is Clockman
			# a grown man is heavy: he comes in slowly and trails a little when you turn
			limbs.pull[0] = lerpf(7.0, 15.0, smoothstep(0, .9, hold_t)) if man else 24.0
			limbs.carry[0] = Vector2(1, .55 if man else .8)
			var hp3 := cam.global_position + Basis(Vector3.UP, yaw) * (Basis(Vector3.RIGHT, pitch * .6) * (Vector3(-.78, .16, -1.95) if man else Vector3(-.62, -.05, -1.35)))
			if man: hp3.y = maxf(hp3.y, global_position.y + 1.72)
			hp3 = _clear(hp3)
			limbs.want[0] = hp3
			if man: holding.grip = limbs.tip[0] + limbs.dirs[0] * .16
			else:
				holding.linear_velocity = (limbs.tip[0] + limbs.dirs[0] * .22 - holding.global_position) * 22
				holding.angular_velocity *= .92
			if man and hold_t > HOLD_TIME: _throw()
	elif throw_t > 0:
		throw_t -= d
		if throw_t <= 0:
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
	shake = .35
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
	throw_t = .24
	clasp_cd = CLASP_REST
	limbs.want[0] = cam.global_position + dir * 2.7 + cam.global_basis.x * -.35
	limbs.pull[0] = 34.0
	limbs.carry[0] = Vector2(1, 1)
	rumble(.6, .6, .12)

func _slash(d: float) -> void:
	if slash_t < 0:
		limbs.want[1] = null
		limbs.spread_want = 0.0
		limbs.fan_up_want = Vector3.UP
		return
	slash_t += d
	var b := cam.global_basis
	var k := clampf((slash_t - .07) / .17, 0, 1)
	k = k * k * (3 - 2 * k)
	var x := lerpf(1.10, -.50, k if slash_dir > 0 else 1 - k)
	var y := lerpf(.34, -.62, k)
	limbs.want[1] = cam.global_position + b * Vector3(x, y, -1.25 - (1 - x * x) * .45)
	limbs.pull[1] = 46.0
	limbs.carry[1] = Vector2(1, 1)
	limbs.spread_want = 1.0 if slash_t < .36 else 0.0
	limbs.fan_up_want = (b * Vector3(.50 * slash_dir, .80, .62)).normalized()   # tilted, so you see the glass and not its edge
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
			shake = .5
			game.hitstop(.045)
	if slash_t > .50: slash_t = -1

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
	shake = 1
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
	shake = .7
	kick_v -= .25
	Fx.ui("hurt", -7)
	if hp <= 0:
		hp = 0
		if holding:
			_throw()
	if hp <= 0: game.lose()
