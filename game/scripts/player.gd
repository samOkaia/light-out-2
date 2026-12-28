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
const CLASP_REST := 1.1             # pause after throwing a man
const CLASP_AGAIN := .35            # and after throwing a thing
const EARLY := .40                  # a press this long before the claw is ready still counts
const LATE := .16                   # and what comes into view this long after a press is still taken
const WIND := .13                   # the claw draws back this long before a throw
const COIL := .07                   # and before it strikes
const HOLD_TIME := 6.0              # the Clasp throws him by itself after this
const THROW := 20.0
const FLY := 40.0                    # speed of the claw on its cable
const GRIP := .18                   # from the wrist of the claw to what it holds
const DRINK := Lamp.DRINK                  # seconds to drink a lamp
const FLICK := 2.4                  # how fast the view must turn (radians per second) to choose the direction of a cut
const HOLD_THRUST := .30            # hold the key this long for a thrust
const HOOK := .20                   # tearing: the Fan is in, seconds
const BREAK := .74                  # he comes apart
const TEAR_END := 1.02
const SHOT := 28.0
const NOISE := 17.0                 # metres at which a shot is heard
var game: Game; var cam := Camera3D.new(); var limbs := Limbs.new(); var yaw := 0.0; var pitch := 0.0; var hp := 100.0; var gloam := 20.0; var ammo := 6; var light := 0.0; var noise := 0.0
var crouch := false; var height := 1.66; var sens := 1.0; var bob := 0.0; var gun := Node3D.new(); var drum: Node3D; var hammer: Node3D; var rec := Vector3.ZERO; var rec_v := Vector3.ZERO; var kick := 0.0; var kick_v := 0.0; var sway := Vector2.ZERO; var shot_cd := 0.0; var reload := 0.0; var drum_a := 0.0; var aim := 0.0
var holding: Node = null; var hold_t := 0.0; var reach: Node = null; var reach_t := 0.0; var throw_t := 0.0; var slash_t := -1.0; var slash_hit := false; var cracked := 0.0; var drinking: Lamp = null; var hurt_t := 0.0; var hurt_from := Vector3.ZERO; var shape := CollisionShape3D.new(); var dip := 0.0; var was_floor := true; var rays := 0.0; var fall_v := 0.0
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
var asked := 0.0                    # the Clasp was pressed just before it was ready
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
var did := {"grab": 0, "throw": 0, "lift": 0, "toss": 0, "drink": 0, "blast": 0, "left": 0, "right": 0, "over": 0, "up": 0, "low": 0, "slam": 0, "thrust": 0, "tear": 0, "clang": 0}
var tears := {}                      # which parts came off
var cut := "left"                    # the move of the Fan now
var chain := 0                       # place in the chain of three
var charge := -1.0                   # seconds the key is down before the cut
var again := false                   # pressed during a cut: the next one follows
var clang := -1.0                    # seconds since a wall stopped the blade
var clang_k := 0.0
var was_k := 0.0
var met := ""                        # what fixed thing the blade went through
var slam_wait := 0.0
var flick := Vector2.ZERO            # how fast the view turns now: left and up are plus
var move_in := Vector2.ZERO
var tear := -1.0                     # seconds into tearing him apart
var tear_how := "waist"
var tear_way := ""
var tear_hit := false
var tear_next := false
var tear_at := Vector3.ZERO
var lift := 0.0                      # the held man is raised over what is low
var tops: Array[Array] = []          # men whose feet were cut away: [man, seconds, direction]
var late := Later.new()

## Runs after the men have been posed.
class Later extends Node:
	var p: Player
	func _process(d: float) -> void:
		if p.tops.size() > 0: p._topple(d)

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
	late.p = self
	late.process_priority = 25
	add_child(late)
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
	move_in = mv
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
	flick = flick.lerp(Vector2(-turn.x, -turn.y), 1 - exp(-20 * d))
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
			var hp_was: float = c.hp
			c.hurt(100 if hd else SHOT, dir, end, "head" if hd else "gun")
			if c.hp < hp_was: game.mark(c.hp <= 0)           # a shield takes it: no mark
		elif c is Prop:
			c.shot(end, dir)
			Fx.burst(end, h.normal, 4, Color("aebbd8"), 3)
		elif c is PhysicalBone3D: c.apply_central_impulse(dir * 22)
		elif c.has_meta("lamp"): c.get_meta("lamp").hit(dir)
		else:
			Fx.burst(end, h.normal, 7, Color("93a4cc"), 3.5, .8, .4)
			Dress.shot(end, h.normal)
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
	var far := REACH_DARK if light < .2 else REACH
	asked = EARLY if act("clasp") else asked - d
	if missed and throw_t > .40 - LATE:                   # it snaps at nothing, and now there is something after all
		reach = _pick(far)
		if reach != null:
			reach_t = 0.0
			throw_t = 0
			missed = false
			Fx.ui("grab", -7)
	if asked > 0 and cracked <= 0 and tear < 0 and (holding or clasp_cd <= 0) and reach == null and not missed:
		asked = 0
		if holding:
			if wind <= 0: wind = WIND
		elif reach == null and drinking == null:
			reach = _pick(far)
			reach_t = 0.0
			Fx.ui("grab" if reach else "slash", -7 if reach else -16)
			if reach == null:
				throw_t = .40
				missed = true
	if act("blast") and cracked <= 0 and gloam >= 25: blast()
	limbs.close_want = .25
	limbs.aim[0] = null
	limbs.elbow[0] = Limbs.ELBOW
	limbs.quick[0] = 0.0
	limbs.body = 0.0
	if reach != null: _reach(d)
	elif drinking != null: _drink(d)
	elif holding != null: _hold(d)
	elif throw_t > 0: _after_throw(d)
	else: limbs.want[0] = null
	if tear >= 0: _tear(d)
	else: _fan(d)

## The claw goes for something. Beyond the arm's reach it is shot off on its cable.
func _reach(d: float) -> void:
	if not is_instance_valid(reach) or (reach is Clockman and not reach.alive()) or (reach is Lamp and not reach.alive):
		reach = null
		limbs.want[0] = null
		limbs.fly = 0
		return
	reach_t += d
	var p := _point(reach)
	var gap: float = limbs.tip[0].distance_to(p)
	limbs.size = _size(reach)
	limbs.close_want = -.12                               # fingers spread wide
	limbs.quick[0] = 1.0
	if reach_t < COIL:                                    # draws back first
		limbs.want[0] = cam.global_transform * Vector3(-.92, .22, -.72)
		limbs.pull[0] = 26.0
		limbs.carry[0] = Vector2(1, 1)
		limbs.aim[0] = (p - limbs.tip[0]).normalized()
	else:
		if not limbs.fired and limbs.fly <= 0:
			limbs.fly = maxf(FLY, gap / .24)
			limbs.fired = p.distance_to(limbs.sho[0]) > Limbs.REACH - .05
			limbs.shock(0, Vector3(0, .1, .8))
			if limbs.fired: Fx.ui("throw", -10)
		limbs.want[0] = p - (p - limbs.sho[0]).normalized() * .14
		limbs.pull[0] = 34.0
		limbs.carry[0] = Vector2.ZERO
		if not limbs.fired: limbs.aim[0] = (p - limbs.sho[0]).normalized()
	if reach_t > COIL and gap < .35 or reach_t > .32 + COIL:
		limbs.bite()
		hold_t = 0
		wind = 0
		if reach is Clockman and not reach.clasped(self): pass         # he has an answer to the claw (a shield, his weight)
		elif reach is Clockman:
			holding = reach
			did.grab += 1
			limbs.vel[0] *= .05                           # his weight stops the claw dead before it pulls
			holding.grab(limbs.tip[0] + limbs.dirs[0] * GRIP)
			lean_v += Vector3(-.10, -.05, .16)            # his weight comes onto your back
			rumble(.5, .3, .15)
			game.whisper("ours.", .25)
		elif reach is Lamp:
			drinking = reach
			limbs.vel[0] *= 0.0
			drinking.drink_start()
		else:
			holding = reach
			holding.take()
			limbs.eye.add_exception(holding)
			did.lift += 1
			limbs.vel[0] *= .2
		reach = null

func _drink(d: float) -> void:
	if not is_instance_valid(drinking) or not drinking.alive or cracked > 0:
		if is_instance_valid(drinking): drinking.drink_stop()
		drinking = null
		limbs.want[0] = null
		return
	hold_t += d
	var k := clampf(hold_t / DRINK, 0, 1)
	var h := drinking.head.global_position
	limbs.want[0] = drinking.grip(k, cam.global_position)        # the lamp says how far it gives
	limbs.aim[0] = (h - limbs.tip[0]).normalized()
	limbs.close_want = .82 + sin(hold_t * 17) * .08       # it swallows
	limbs.size = _size(drinking)
	limbs.pull[0] = 26.0
	limbs.carry[0] = Vector2.ZERO
	limbs.gulp(k)
	drinking.drink(k, limbs.palm.global_transform)
	gloam = minf(100, gloam + 34.0 / DRINK * d)
	if k >= 1:
		drinking.go_dark("drunk")
		did.drink += 1
		drinking = null
		limbs.want[0] = null
		if gloam >= 100: crack()

func _hold(d: float) -> void:
	if not is_instance_valid(holding) or (holding is Clockman and not holding.alive()):
		holding = null
		limbs.want[0] = null
		return
	hold_t += d
	limbs.close_want = 1.0
	limbs.size = _size(holding)
	var man := holding is Clockman
	# a grown man is heavy: he comes in slowly and trails a little when you turn
	limbs.pull[0] = lerpf(7.0, 15.0, smoothstep(0, .9, hold_t)) if man else lerpf(20.0, 9.0, clampf(holding.mass / 40, 0, 1))
	limbs.carry[0] = Vector2(1, .55 if man else .8)
	limbs.elbow[0] = .75
	limbs.body = .34 if man else minf(holding.wide + .05, .4)
	# broad things hang to the left and lower: you always see past them
	var spread := 0.0 if man else .62 if holding.kind == "Shield" and holding.age == 0 else clampf(holding.wide - .2, 0, .3)
	var at := cam.global_position + Basis(Vector3.UP, yaw) * (Basis(Vector3.RIGHT, pitch * .6) * (Vector3(-.80, .14, -1.52 - holding.girth) if man else Vector3(-.62 - spread, -.06 - spread * .55, -1.22)))
	if man:
		at.y = maxf(at.y, global_position.y + 1.70 * holding.body.tall)
		at += cam.global_basis * Vector3(sin(holding.struggle) * .010, sin(holding.struggle * .83) * .012, 0)   # he fights it
	else: at.y -= .10 * exp(-hold_t * 5) + minf(holding.mass, 9) * .008      # things sag by their weight
	if wind > 0:                                          # drawn back over the shoulder before it flies
		at += cam.global_basis * Vector3(-.26, .18, .62)
		limbs.pull[0] = 30.0
	if tear >= 0: at += _tear_claw()
	if man: at = _room_for_him(at)
	at = _clear(at)
	limbs.want[0] = at
	var g: Vector3 = limbs.tip[0] + limbs.dirs[0] * GRIP
	if man: holding.grip = g
	else:
		holding.linear_velocity = ((limbs.tip[0] + limbs.dirs[0] * (.12 + holding.wide * .95) - holding.global_position) * 22).limit_length(28)
		holding.angular_velocity *= .92
	if wind > 0:
		wind -= d
		if wind <= 0: _throw()
	elif man and hold_t > HOLD_TIME * holding.stays and tear < 0: wind = WIND

## His legs hang below the claw: they are not dragged through cars and walls. He is lifted over what is low, kept nearer before what is high.
func _room_for_him(at: Vector3) -> Vector3:
	var tip: Vector3 = limbs.tip[0]
	var o := cam.global_position
	var v := Vector3(tip.x - o.x, 0, tip.z - o.z) if Vector2(tip.x - o.x, tip.z - o.z).length() > 1.6 else Vector3(at.x - o.x, 0, at.z - o.z)
	var L := v.length()
	if L < .05: return at
	v /= L
	var low := 0.0
	var foot := tip.y - 1.70
	for i in 3:
		var y: float = maxf(foot + .12 + i * .55, global_position.y + .2)
		var a := Vector3(o.x, y, o.z)
		var h := _clear_line(a, a + v * (L + .34))
		if not h.is_empty(): low = maxf(low, y)
	lift = move_toward(lift, clampf(low - global_position.y + .55, 0, 1.35) if low > 0 else 0.0, get_process_delta_time() * (5.0 if low > 0 else 1.6))
	at.y += lift
	if lift > .1 and L > 2.0: at = tip.lerp(at, .35) + Vector3.UP * lift * .6      # first up, then in
	return at

func _after_throw(d: float) -> void:
	throw_t -= d
	limbs.carry[0] = Vector2(1, 1)
	limbs.quick[0] = 1.0
	if missed:                                            # snaps at nothing: a short shot of the claw, and back
		if throw_t > .33:
			limbs.want[0] = cam.global_transform * Vector3(-.92, .22, -.72)
			limbs.pull[0] = 26.0
		else:
			limbs.want[0] = cam.global_transform * Vector3(-.36, -.02 + throw_t * .4, -1.60)
			limbs.aim[0] = (ahead() + cam.global_basis.x * .12).normalized()
			limbs.pull[0] = 26.0
		limbs.size = .06
		limbs.close_want = -.12 if throw_t > .17 else 1.0
	else:                                                 # follows through past the point where it let go, and sinks
		limbs.want[0] = cam.global_transform * Vector3(-.42, .34 - (.36 - throw_t) * 1.1, -1.55)
		limbs.pull[0] = 27.0
		limbs.close_want = -.10
	if throw_t <= 0:
		missed = false
		limbs.want[0] = null
		limbs.tired(0)

func _clear(p: Vector3) -> Vector3:
	var o := cam.global_position
	var h := _clear_line(o, p + (p - o).normalized() * .45)
	return p if h.is_empty() or h.collider == holding else o + (p - o).normalized() * maxf(.7, o.distance_to(h.position) - .45)

func _point(n: Node) -> Vector3:
	return n.middle() + Vector3.UP * .2 if n is Clockman else (n.head.global_position + Vector3(0, -.2, 0) if n is Lamp else n.global_position)

## The spot of this thing that lies nearest to where you look; exactly there if you look at any part of it.
func _near_spot(n: Node, o: Vector3, dir: Vector3) -> Vector3:
	if n is Lamp: return _point(n)
	var X: Transform3D
	var half: Vector3
	if n is Clockman:
		X = Transform3D(Basis.IDENTITY, n.global_position + Vector3.UP * .95)
		half = Vector3(.26, .85, .26)
	else:
		X = n.global_transform.orthonormalized()
		half = n.room * .5
	var inv := X.affine_inverse()
	var a := inv * o
	var v := inv.basis * dir
	var q := Vector3.ZERO
	for i in 4: q = (a + v * maxf(0, (q - a).dot(v))).clamp(-half, half)
	return X * q

## What the claw would take now. Looking at any part of a thing is enough, and close by is close enough:
## the nearer the thing, the wider the claw helps.
func _pick(far: float) -> Node:
	var best: Node = null
	var score := 1.0
	var o := cam.global_position
	var dir := ahead()
	var all: Array = game.men + game.street.lamps + game.props
	for n: Node in all:
		if n is Lamp and not n.alive or n is Prop and n.held: continue
		var c := _point(n)
		var L := c.distance_to(o)
		if L > (far + 1.5 if n is Lamp else far) or L > 1.2 and (c - o).dot(dir) < 0: continue
		var p := _near_spot(n, o, dir)
		var a := (p - o).angle_to(dir) if p.distance_to(o) > .05 else 0.0
		var lim := (.40 if L < 3 else .22) if n is Clockman else .20 if n is Lamp else lerpf(.34, .13, clampf((L - 1.5) / 4.5, 0, 1))
		if a > lim: continue
		var s := a / lim * .75 + L * .03
		if a > .015: s += 0.0 if n is Clockman else .15 if n is Lamp or n.wide > .09 else .22      # what you look straight at always wins
		if n == target: s -= .08                          # and it does not jump to and fro between two neighbours
		if s < score and (_open(p, n) or _open(c, n) or n is Prop and _open(c + Vector3.UP * (n.room.y * .4 + .05), n)):
			score = s
			best = n
	return best

## Something broke in the claw or on the way to it: nothing may keep pointing at it.
func lost(n: Node) -> void:
	if holding == n: holding = null
	if reach == n:
		reach = null
		limbs.fly = 0
	if target == n: target = null

## Which way to let go so that it arrives where you look, whatever it weighs. A man near that line is the one you mean.
func _throw_way(from: Vector3, speed: float) -> Vector3:
	var o := cam.global_position
	var dir := ahead()
	var to := o + dir * 16                                 # farther than this it may drop: a flat throw feels hard, a lob does not
	var h := _clear_line(o + dir * .5, to)
	if not h.is_empty(): to = h.position
	var best := .10
	for e in game.men:
		if e == holding: continue
		var at := e.middle()
		var L := at.distance_to(o)
		if L > 26: continue
		var a := (_near_spot(e, o, dir) - o).angle_to(dir)
		if a < best and _open(at):
			best = a
			to = at + e.velocity * minf(L / speed, .8)
	var t := from.distance_to(to) / speed
	return (to - from + Vector3.UP * 4.9 * t * t).normalized()

func _throw() -> void:
	Fx.ui("throw", 0)
	lean_v += Vector3(-.30, -.16, -.34)
	limbs.shock(0, Vector3(.1, 0, -1.0))
	wind = 0
	missed = false
	if holding is Clockman:
		did.throw += 1
		holding.release(_throw_way(holding.middle(), THROW * holding.flies) * THROW * holding.flies)
		game.mark(true)
		clasp_cd = CLASP_REST
	else:
		did.toss += 1
		var v := Prop.pace(holding.mass)
		limbs.eye.remove_exception(holding)
		holding.let_go()
		holding.hot = 2.2
		holding.linear_velocity = _throw_way(holding.global_position, v) * v
		holding.angular_velocity = Vector3(randf_range(-9, 9), randf_range(-5, 5), randf_range(-9, 9))
		clasp_cd = CLASP_AGAIN
	holding = null
	throw_t = .36
	rumble(.9, .8, .16)

# ---------------------------------------------------------------- the Fan
## Each move: three points of the wrist (start, middle, end), three directions of the Fan, which way its flat side faces at start and end
## (all in view space), where the elbow stands, seconds of drawing back, of cutting, and until the next may start, damage, how hard your view goes along.
const MOVES := {
	"left": [[Vector3(1.20, .30, -.72), Vector3(.52, .02, -1.36), Vector3(-.36, -.18, -.94)], [Vector3(.85, .42, -.30), Vector3(.05, .10, -1), Vector3(-.95, -.16, -.32)], [Vector3(-.12, .55, .83), Vector3(.42, .80, .42)], Vector2(.2, .05), .06, .15, .50, 50.0, Vector3(.03, .10, .14)],
	"right": [[Vector3(-.34, .24, -.90), Vector3(.40, .00, -1.40), Vector3(1.22, -.24, -.86)], [Vector3(-.92, .30, -.25), Vector3(-.02, .05, -1), Vector3(.93, -.18, -.32)], [Vector3(.12, .55, .83), Vector3(-.42, .80, .42)], Vector2(-.25, .3), .06, .15, .50, 50.0, Vector3(.03, -.10, -.14)],
	"up": [[Vector3(.80, -.70, -.66), Vector3(.52, -.24, -1.34), Vector3(.30, .34, -1.14)], [Vector3(.12, -.90, -.40), Vector3(-.04, -.30, -1), Vector3(-.30, .90, -.40)], [Vector3(.60, .0, .80), Vector3(.40, .25, .88)], Vector2(1.0, 1.05), .08, .16, .56, 50.0, Vector3(.16, .02, .04)],
	"over": [[Vector3(.52, .46, -.84), Vector3(.34, .34, -1.34), Vector3(.04, -.42, -1.18)], [Vector3(.10, .95, -.05), Vector3(.0, .45, -1), Vector3(-.16, -.76, -.62)], [Vector3(.42, -.05, .90), Vector3(.52, .40, .76)], Vector2(2.0, .95), .11, .14, .62, 65.0, Vector3(-.20, .02, -.05)],
	"low": [[Vector3(1.18, -.50, -.62), Vector3(.55, -.62, -1.26), Vector3(-.36, -.56, -1.06)], [Vector3(.93, -.20, -.30), Vector3(.05, -.24, -1), Vector3(-.94, -.20, -.30)], [Vector3(-.10, .93, .35), Vector3(.15, .90, .40)], Vector2(.8, .8), .07, .17, .58, 50.0, Vector3(-.03, .09, .10)],
	"slam": [[Vector3(.46, .52, -.76), Vector3(.24, .30, -1.38), Vector3(.06, -.74, -1.02)], [Vector3(.06, .95, .10), Vector3(.0, .40, -1), Vector3(.0, -.93, -.38)], [Vector3(.42, -.05, .90), Vector3(.52, .30, .80)], Vector2(2.0, .95), .08, .12, .74, 50.0, Vector3(-.34, .0, .05)],
	"thrust": [[Vector3(.84, -.10, -.74), Vector3(.52, -.18, -1.18), Vector3(.14, -.20, -1.56)], [Vector3(-.42, .16, -1), Vector3(-.22, .10, -1), Vector3(-.06, .08, -1)], [Vector3(.50, .80, .30), Vector3(-.60, .75, .30)], Vector2(.95, .85), .0, .085, .60, 65.0, Vector3(.05, .0, -.06)]}
const FEEL := {"up": "over", "low": "left"}

## Which move your hands ask for in this moment: the flick of the view, then the keys, then the next one of the chain.
func _choose() -> String:
	if not is_on_floor() and global_position.y > .25: return "slam"
	if absf(flick.x) > FLICK or absf(flick.y) > FLICK * .7:
		if absf(flick.x) > absf(flick.y) * 1.3: return "left" if flick.x > 0 else "right"
		return "up" if flick.y > 0 else "over"
	if crouch: return "low"
	if dash: return "over"
	if move_in.y > .4: return "up"
	if absf(move_in.x) > .4: return "left" if move_in.x < 0 else "right"
	return ["left", "right", "over"][chain]

func _fan(d: float) -> void:
	since += d
	limbs.quick[1] = 0.0
	limbs.carry[1] = Vector2(1, 1)
	if since > .75 and slash_t < 0: chain = 0
	var man := holding is Clockman
	var hit_key := act("fan") and cracked <= 0
	if hit_key and man and wind <= 0 and slash_t < 0 and charge < 0:
		tear_next = true
	if tear_next:
		if not man: tear_next = false
		elif not limbs.fired and hold_t > .22:
			tear_next = false
			_tear_start()
			return
	elif hit_key and charge < 0 and slash_t < 0: charge = 0.0
	elif hit_key and slash_t > MOVES[cut][6] * .45: again = true      # remembered: the next one follows at once
	if charge >= 0:
		charge += d
		if charge < HOLD_THRUST:
			cut = _choose()
			_pose(cut, 0, 30.0)
			if not down("fan"): _start(cut)
		else:                                             # drawn back like a bolt; the Fan stays shut
			var k := smoothstep(HOLD_THRUST, HOLD_THRUST + .25, charge)
			_pose("thrust", 0, 18.0)
			limbs.want[1] += cam.global_basis * Vector3(sin(charge * 31) * .004, sin(charge * 27) * .004, .10 * k)
			if not down("fan") or charge > 2.5: _start("thrust")
		return
	if slash_t < 0:
		limbs.want[1] = null
		limbs.aim[1] = null
		limbs.fan_up_want = null
		limbs.spread_want = 0.0
		return
	_cutting(d)

func _start(m: String) -> void:
	cut = m
	charge = -1
	slash_t = 0
	slash_hit = false
	was_k = 0
	met = ""
	clang = -1
	again = false
	limbs.blade_was = Vector3.ZERO
	did[m] += 1
	chain = 1 if m == "left" else 2 if m == "right" else 0
	Fx.ui("slash", -3 if m in ["over", "slam", "thrust"] else -5)
	if m == "thrust": velocity += Basis(Vector3.UP, yaw) * Vector3(0, 0, -2.6)

## The Fan at share k of a move (0 drawn back, 1 carried through).
func _pose(m: String, k: float, hard: float) -> void:
	var M: Array = MOVES[m]
	var b := cam.global_basis
	var late := clampf(k * 1.10 - .10, 0, 1)              # shoulder and elbow lead, the wrist whips after them
	limbs.want[1] = cam.global_transform * _through(M[0], k)
	limbs.aim[1] = (b * _through(M[1], late)).normalized()
	limbs.fan_up_want = (b * M[2][0].lerp(M[2][1], k)).normalized()
	limbs.elbow[1] = lerpf(M[3].x, M[3].y, k)
	limbs.pull[1] = hard
	limbs.quick[1] = 1.0
	# never into the ground: the whole cut is lifted, except where the blow is meant for it
	var low: float = minf(limbs.want[1].y, limbs.want[1].y + limbs.aim[1].y * Limbs.TOOL) - global_position.y - (.10 if m != "slam" else .0)
	if low < 0: limbs.want[1].y -= low

static func _through(P: Array, k: float) -> Vector3:
	var c: Vector3 = P[1] * 2 - (P[0] + P[2]) * .5
	return P[0].lerp(c, k).lerp(c.lerp(P[2], k), k)

func _cutting(d: float) -> void:
	var M: Array = MOVES[cut]
	var c: float = M[4]
	var x: float = M[5]
	if cut == "slam" and slash_t >= c and slash_t - d < c + .0001 and not is_on_floor() and slam_wait < .55:
		slam_wait += d                                    # hangs over you until you are nearly down
		velocity.y -= 26 * d
		_pose("slam", 0, 34.0)
		limbs.spread_want = 1.0
		if global_position.y - Game.ground(global_position) > .75 or velocity.y > 0: return
	slash_t += d
	var t := slash_t
	if clang >= 0:                                        # stopped by something solid: bounces back a little way, then sinks home
		clang += d
		var back := .26 * sin(minf(clang / .30, 1) * PI * .5)
		_pose(cut, maxf(0, clang_k - back), 40.0)
		limbs.quick[1] = .8
		limbs.spread_want = 1.0 if clang < .12 and cut != "thrust" else 0.0
		if clang > .34: _end()
		return
	var k := clampf((t - c) / x, 0, 1)
	k = k * k * k * (10 - 15 * k + 6 * k * k)             # speed rises and falls like a purposeful human blow
	var on := clampf((t - c - x) / .16, 0, 1)
	_pose(cut, k, 75.0 if t < c + x + .05 else 26.0)
	if on > 0:                                            # carried past the end by its own weight
		limbs.want[1] += cam.global_basis * ((M[0][2] - M[0][1]) * .16 * (1 - (1 - on) * (1 - on)))
	limbs.spread_want = (1.0 if t > c * .4 and t < c + x + .15 else 0.0) if cut != "thrust" else (.16 if k > .8 and t < .22 else 0.0)
	if k > .06 and k < .97 and limbs.strike(cam.global_basis * (_through(M[0], minf(k + .1, 1)) + _through(M[1], minf(k + .1, 1)) - _through(M[0], k) - _through(M[1], k)).normalized(), k < .35):
		if not slash_hit: _blow()
		var way := cam.global_basis * (_through(M[0], minf(k + .1, 1)) - _through(M[0], k)).normalized()
		if met == "": met = Dress.slash(limbs.touch, limbs.fan_up, way, .5)
		_clang(lerpf(was_k, k, limbs.touch_k))
		_pose(cut, clang_k, 90.0)
		return
	was_k = k
	if not slash_hit and t > c + x * .55 + .03: _blow()
	if t > c + x + .16:                                   # lets go: slow and heavy on its way home
		limbs.want[1] = null
		limbs.aim[1] = null
		limbs.fan_up_want = null
		limbs.quick[1] = 0.0
		if t - d <= c + x + .16: limbs.tired(1)
	if t > M[6]: _end()

func _end() -> void:
	if clang >= 0: limbs.tired(1)
	slash_t = -1
	slam_wait = 0
	since = 0
	clang = -1
	if again:
		again = false
		charge = 0.0

func _clang(k: float) -> void:
	clang = 0
	clang_k = k
	did.clang += 1
	var at: Vector3 = limbs.touch
	if met == "":
		Dress.scar(at, limbs.touch_n, (cam.global_basis * (MOVES[cut][0][2] - MOVES[cut][0][0])).slide(limbs.touch_n).normalized(), .5, "stone")
	if met in ["", "iron"]: Fx.burst(at, limbs.touch_n, 16, Color("ffd9a0"), 6, .55, .32)
	Fx.burst(at, limbs.touch_n, 6, Color("dfe8ff"), 3, .8, .5)
	Fx.light(at + limbs.touch_n * .15, Color("ffc890"), 3.0, 4)
	Fx.play("tin%d" % (randi() % 2), at, 0)
	Fx.play("hit", at, -8)
	limbs.shock(1, cam.global_basis.inverse() * limbs.touch_n * 2.4)
	lean_v += Vector3(.05, 0, -.10 if limbs.touch_n.dot(cam.global_basis.x) > 0 else .10)
	rumble(.7, .3, .10)
	game.hitstop(.03)

## Is this point (seen from the eyes) where the move cuts?
func _in_cut(m: String, v: Vector3) -> bool:
	var flat := Vector3(v.x, 0, v.z)
	var l := flat.length()
	var f := flat.dot(Basis(Vector3.UP, yaw) * Vector3.FORWARD)
	match m:
		"thrust": return f > 0 and l < 3.9 and (v - ahead() * v.dot(ahead())).length() < .60
		"slam": return l < 2.5 and f > -.3 * l
		"up", "over": return l < 3.0 and (l < .8 or f > .86 * l)
		"low": return l < 3.2 and (l < .8 or f > .30 * l)
	return l < 3.1 and (l < .8 or f > .45 * l)

## Nothing solid between your eyes and this point (the thing itself does not count).
func _open(at: Vector3, thing: Node = null) -> bool:
	var h := _clear_line(cam.global_position, at)
	return h.is_empty() or h.collider == thing

## The moment the edge goes through what stands there. Nothing behind a wall is hit.
func _blow() -> void:
	slash_hit = true
	var b := cam.global_basis
	var f := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var side := b.x * (-1.0 if cut in ["left", "low"] else 1.0 if cut == "right" else 0.0)
	var plane: Vector3 = limbs.fan_up
	var any := false
	var M: Array = MOVES[cut]
	for e: Clockman in game.men.duplicate():
		var at := e.middle()
		var v := at - cam.global_position
		if e != holding and e.blade(self): any = true
		if e == holding or not _in_cut(cut, v) or not (_open(at) or _open(e.head_pos())): continue
		var out := Vector3(v.x, 0, v.z).normalized()
		var dir := (out * .8 + side * .7).normalized()
		match cut:
			"up": dir = (out * .45 + Vector3.UP).normalized()
			"over": dir = (out * .6 + Vector3.DOWN * .6).normalized()
			"thrust": dir = f
			"slam": dir = (out + Vector3.UP * .5).normalized()
		any = true
		var spot := at
		if cut == "low": spot = e.global_position + Vector3.UP * .45
		elif cut in ["over", "up"]: spot = at + Vector3.UP * .2
		var stopped := e.blocks(dir, spot, "slash")
		if e.hp <= M[7] and not stopped:                  # the last blow takes something off
			e.fell = "slash"
			Gore.cut(e, _part_of(e, cut), plane, dir)
		if e.alive(): e.hurt(M[7], dir, spot, "slash")
		if not stopped: game.mark(e.hp <= 0)
		if e.alive() and e.bleed < 0 and not stopped: _effect(e, out, side)
	for e in game.fallen:
		var v := e.middle() - cam.global_position
		if e.st > .2 and _in_cut(cut, v):
			e.shove(e.middle(), (v.normalized() + side + Vector3.UP * .4).normalized())
			Gore.hit(e.middle(), v.normalized(), .5)
	for p: Prop in game.props.duplicate():
		if p == holding or p.held: continue
		var v := p.global_position - cam.global_position
		var need := .82 if cut in ["over", "up", "thrust"] else .5
		if v.length() > 2.9 or v.normalized().dot(ahead() if cut != "low" else (f + Vector3.DOWN * .6).normalized()) < need or not _open(p.global_position, p): continue
		# the real plane of the Fan, moved no further than it takes to go through the thing
		var o := plane.dot(limbs.tip[1] - p.global_position)
		var way := (v.normalized() * .5 + (side if side != Vector3.ZERO else Vector3.UP if cut == "up" else Vector3.DOWN * .5 if cut in ["over", "slam"] else f)).normalized()
		p.cut(p.global_position + plane * clampf(o, -p.wide * .5, p.wide * .5), plane, way)
		any = true
	# stalls, awnings, windows, iron: they know themselves what a blade does to them
	var way := (f * .4 + (side if side != Vector3.ZERO else Vector3.UP if cut == "up" else f if cut == "thrust" else Vector3.DOWN)).normalized()
	met = Dress.slash(limbs.want[1] + limbs.aim[1] * .55 if limbs.want[1] != null else limbs.tip[1], plane, way)
	any = any or met != ""
	if cut != "low" and cut != "slam":
		for l in game.street.lamps:
			if l.alive and l.head.global_position.distance_to(cam.global_position) < 2.9: l.smash(ahead())
	if cut == "slam":
		lean_v += Vector3(-.5, 0, 0)
		var at := global_position + f * 1.5 + Vector3.UP * .05
		Fx.burst(at, Vector3.UP, 14, Color("93a4cc"), 5, 1.0, .5)
		Fx.play("hit", at, 0)
		limbs.jolt(Vector3(0, .9, 0))
		game.shove_props(global_position, 2.2, f * 5)
	if any:
		Fx.ui("hit", -5)
		lean_v += M[8]                                    # the view gives along with the blow
		rumble(.4, .5, .08)
		game.hitstop(.045 if cut not in ["over", "slam", "thrust"] else .06)

func _part_of(e: Clockman, m: String) -> String:
	if e.parts_at(m) != "": return e.parts_at(m)
	match m:
		"up": return "head"
		"low": return "legL" if randf() < .5 else "legR"
		"thrust", "slam": return ""
		"over": return _arm_on(e, 1.0 if randf() < .5 else -1.0)
	return "waist" if randf() < .6 else "head"

## His arm (or leg) on the left (-1) or right (1) of your view.
func _arm_on(e: Clockman, x: float, what := "arm") -> String:
	var bone := "thigh" if what == "leg" else what
	var r := (_bone(e, bone + "R") - _bone(e, bone + "L")).dot(cam.global_basis.x)
	return what + ("R" if r * x > 0 else "L")

func _bone(e: Clockman, n: String) -> Vector3: return e.sk.global_transform * e.sk.get_bone_global_pose(e.body.id[n]).origin

func _effect(e: Clockman, out: Vector3, side: Vector3) -> void:
	if not e.gives_way(cut): return
	match cut:
		"left", "right": e.velocity += side * 2.2
		"up":                                             # off his feet
			e.velocity = out * 2.2 + Vector3.UP * 5.4
			e.move_and_slide()
			e.stunned = 1.3
		"low": topple(e, side + out * .25)
		"over":
			e.stunned = 1.4
			e.body.impulse(Vector3(-5, 0, 2), Vector3(0, -1.6, 0))
		"thrust":
			e.velocity += out * 6.0
			e.stunned = 1.0
		"slam":
			e.velocity += out * 4.0
			topple(e, out)

## His feet are cut away: he falls flat and has to get up again.
func topple(e: Clockman, way: Vector3) -> void:
	e.stunned = 2.1
	for q in tops:
		if q[0] == e: return
	tops.append([e, 0.0, Vector3(way.x, 0, way.z).normalized()])

func _topple(d: float) -> void:
	for i in range(tops.size() - 1, -1, -1):
		var q := tops[i]
		if not is_instance_valid(q[0]) or q[0].state != Clockman.S.STUN or q[1] > 2.1:
			tops.remove_at(i)
			continue
		q[1] += d
		var t: float = q[1]
		var a := smoothstep(0, .42, t * t / .42 if t < .42 else .42) * 1.45 - .10 * maxf(0, sin((t - .42) * 14)) * exp(-(t - .42) * 9) * float(t > .42)
		a *= 1 - smoothstep(1.35, 2.05, t)
		var e: Clockman = q[0]
		var o := e.base
		var ax := Vector3.UP.cross(q[2]).normalized()
		var B := Basis(ax, a)
		var X := e.model.global_transform
		e.model.global_transform = Transform3D(B * X.basis, o + B * (X.origin - o) + Vector3.UP * .13 * sin(a))

# ---------------------------------------------------------------- tearing him apart
func _tear_start() -> void:
	tear = 0
	tear_hit = false
	limbs.blade_was = Vector3.ZERO
	var e: Clockman = holding
	var m := ""
	if absf(flick.x) > FLICK or absf(flick.y) > FLICK * .7:
		if absf(flick.x) > absf(flick.y) * 1.3: m = "l" if flick.x > 0 else "r"
		else: m = "u" if flick.y > 0 else "d"
	elif crouch: m = "d"
	elif move_in.y < -.4: m = "u"
	elif move_in.y > .4: m = "d"
	elif absf(move_in.x) > .4: m = "l" if move_in.x < 0 else "r"
	tear_way = m
	tear_how = {"": "waist", "u": "head", "l": _arm_on(e, -1), "r": _arm_on(e, 1), "d": _arm_on(e, 1, "leg")}[m]
	for w: String in [tear_how, "waist"]:                 # already gone: take the next best
		if not _gone(e, w):
			tear_how = w
			break
	Fx.ui("slash", -9)

func _gone(e: Clockman, w: String) -> bool: return not e.whole(w)

## Where the Fan pulls to, in view space.
func _tear_dir() -> Vector3:
	match tear_how:
		"waist": return Vector3(.62, -.62, .30)
		"head": return Vector3(.50, .85, .10)
		"legL", "legR": return Vector3(.55, -.80, .20)
	return Vector3(-.80 if tear_way == "l" else 1.0, -.05, .28)

## How the claw pulls against it.
func _tear_claw() -> Vector3:
	var k := smoothstep(HOOK, BREAK, tear)
	var v := -_tear_dir()
	var o := Vector3(v.x * .30 - .06, v.y * .22, v.z * .1) * k * k
	o += Vector3(sin(tear * 53), sin(tear * 47 + 1), 0) * .010 * k
	if tear > BREAK: o += Vector3(-.34, .16, .10) * (1 - exp(-(tear - BREAK) * 16)) * (1 - smoothstep(BREAK + .12, TEAR_END, tear))
	# an arm on the far side: he is brought over, so the Fan can stand above him instead of reaching across your eyes
	if tear_way == "l": o += Vector3(.42, .02, .16) * smoothstep(0, HOOK + .1, tear) * (1 - smoothstep(BREAK + .1, TEAR_END, tear))
	return cam.global_basis * o

func _tear_spot(e: Clockman) -> Vector3:
	match tear_how:
		"waist": return _bone(e, "hips") + Vector3.UP * .06
		"head": return e.head_pos()
		"armL": return _bone(e, "foreL")
		"armR": return _bone(e, "foreR")
		"legL": return _bone(e, "shinL").lerp(_bone(e, "thighL"), .4)
	return _bone(e, "shinR").lerp(_bone(e, "thighR"), .4)

func _tear(d: float) -> void:
	tear += d
	since = 0
	var b := cam.global_basis
	var e := holding as Clockman
	if tear < BREAK and (e == null or cracked > 0):       # he died or slipped away
		tear = -1
		limbs.want[1] = null
		limbs.tired(1)
		return
	limbs.quick[1] = 1.0
	limbs.carry[1] = Vector2(1, 1)
	limbs.elbow[1] = -.15 if tear_way == "l" else .85 if tear_how != "head" else .2
	if tear < BREAK:
		var spot := _tear_spot(e)
		var pull := b * _tear_dir().normalized()
		var k := smoothstep(HOOK, BREAK, tear)
		var way := (spot - limbs.sho[1]).normalized()
		# the closed Fan goes in from its own side and hooks behind him, then hauls
		var to := (way - pull * .30).normalized()
		var in_ := smoothstep(0, HOOK, tear)
		tear_at = spot
		limbs.aim[1] = to
		limbs.want[1] = spot - to * lerpf(1.15, .52, in_) + pull * (.04 + .15 * k * k) + b * Vector3(sin(tear * 49 + 2), sin(tear * 57), 0) * .012 * k
		limbs.pull[1] = lerpf(24.0, 34.0, in_)
		limbs.fan_up_want = (b * Vector3(.3, .5, .8)).normalized()
		limbs.spread_want = .22 * in_
		if tear > HOOK:
			if tear - d <= HOOK:
				Fx.play("hit", spot, -6)
				Gore.hit(spot, pull, .7)
				lean_v += Vector3(.04, -.05, .05)
				rumble(.3, .4, .5)
			Gore.strain(e, k)
			# his body follows the pull: legs drawn towards the Fan
			var h := minf(d, .05)
			if not tear_how in ["head", "armL", "armR"]: e.vel2 += pull * 60 * k * h
			else: e.vel1 += pull * 16 * k * h
			e.body.impulse(Vector3(0, 0, sin(tear * 40) * 6 * k) * h * 8, Vector3.ZERO)
		return
	if not tear_hit:
		tear_hit = true
		did.tear += 1
		tears[tear_how.left(3)] = tears.get(tear_how.left(3), 0) + 1
		var pull := b * _tear_dir().normalized()
		var normal := Vector3.UP
		if tear_how.begins_with("arm"): normal = pull
		elif tear_how == "waist": normal = (_bone(e, "chest") - _bone(e, "hips")).normalized()
		e.fell = "tear"
		if not Gore.cut(e, tear_how, normal, pull) and e.alive(): e.hurt(300, pull, tear_at, "tear")
		Fx.ui("hit", 0)
		Fx.play("hit", tear_at, 0)
		game.mark(not e.alive())
		game.hitstop(.07)
		limbs.shock(0, Vector3(-1.6, .7, .5))
		limbs.shock(1, _tear_dir() * 1.8)
		lean_v += Vector3(-.10, .06, .22)
		rumble(1, 1, .16)
		if not e.alive():
			holding = null
			throw_t = .30
			missed = false
			clasp_cd = .5
	# both limbs fly apart with what they have
	var q := tear - BREAK
	limbs.want[1] = cam.global_transform * (Vector3(.62, -.10, -1.20) + _tear_dir() * Vector3(.62, .52, .5) * (1 - exp(-q * 14)))
	limbs.aim[1] = (b * (_tear_dir() + Vector3(0, 0, -.7))).normalized()
	limbs.pull[1] = 30.0
	limbs.spread_want = .22 if q < .16 else 0.0
	if tear > TEAR_END:
		tear = -1
		limbs.want[1] = null
		limbs.aim[1] = null
		limbs.fan_up_want = null
		limbs.tired(1)

## Half the width of what the claw has to close on.
func _size(n: Node) -> float: return .19 if n is Clockman else .12 if n is Lamp else n.wide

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
