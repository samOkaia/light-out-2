class_name Clockman extends CharacterBody3D
## Noonday's standard gunman: walks a round, gets suspicious, warns the others, then comes to you.
## Thinking and walking run in the physics step; the pose is made once per drawn frame, so he is smooth at any rate.
enum S { PATROL, SUSPECT, FIGHT, STRIKE, ACT, STUN, HELD, DEAD }      # ACT: whatever only this kind does, see _act()
const CREW := ["istra", "venn", "neri", "istra", "tovan", "sorel"]
static var born := 0
## The next of Noonday's five men. Without the downloaded files (tools/setup.sh gets them) our own Clockman stands in.
static func _next_model() -> PackedScene:
	born += 1
	var f := "res://assets/cast/%s.glb" % CREW[born % CREW.size()]
	return load(f) if ResourceLoader.exists(f) else load("res://assets/clockman.glb")
const ROOM := AABB(Vector3(-1.3, -.5, -1.3), Vector3(2.6, 3.0, 2.6))
const BALL := Vector3(0, -.07, -.13)       # ball of the foot, seen from the ankle
const LEG := .855                          # thigh + shin, almost straight
const NECK := 1.50                         # height at which the claw holds him
# ---- tuning
const SHOT_DAMAGE := 5.0
const STRIKE_DAMAGE := 13.0
const WALK := 1.25
const PRESS := 3.2
const RUN := 3.9
const AIM_TIME := .60
const SEES_IN_DARK := 5.5                  # how near he must be to see you standing in the dark

# ---- what differs from kind to kind; set in _kind()
var kind := "clockman"
var files: Array[String] = []              # models of this kind; empty: Noonday's five gunmen
var full := 100.0                          # health at the start
var walk := WALK
var press := PRESS                         # speed near you, and far from you
var run := RUN
var near_you := 1.5                        # how close he wants to come when it is his turn, and when not
var near_wait := 3.6
var strike_at := 2.0                       # starts a blow when you are this near
var strike_damage := STRIKE_DAMAGE
var shoots := true
var sees_dark := SEES_IN_DARK
var firm := 0.0                            # 0: every hit staggers him, 1: none does
var girth := 0.0                           # metres he is thicker than a Clockman
var flies := 1.0                           # share of the full throwing speed
var stays := 1.0                           # share of the time the claw can hold him
var weight := 1.0                          # of his fallen body
var step_db := 0.0
var quick := 1.0                            # seconds his steps take, against a Clockman's
# what the mind asks for in this tick
var mv := Vector3.ZERO
var face := 0.0
var top := 0.0

var dummy := false                         # only stands there (speed test)
var asleep := false                        # built at the start, waiting for his entrance
var state := S.PATROL
var hp := 100.0
var body := Body.new()
var model: Node3D
var sk: Skeleton3D
var player: Player
var game: Game
var shape := CollisionShape3D.new()
var meshes: Array[MeshInstance3D] = []
# mind
var route: Array[Vector3] = []
var leg := 0
var wait := 0.0
var yaw := 0.0
var yaw_v := 0.0
var yaw_was := 0.0
var seen := 0.0
var rate := 0.0
var clear := false                         # nothing solid between his face and yours
var knows := false                         # he can see you now
var lost := 0.0
var last := Vector3.ZERO
var look := Vector3.ZERO
var think := randf() * .08
var alert_in := -1.0
var st := 0.0
var cool := 1.5
var burst := 0
var aiming := 0.0
var stunned := 0.0
var strafe := 1.0
var struck := false
var path := PackedVector3Array()
var path_i := 0
var path_t := 0.0
# walking
var phase := randf()
var spd := 0.0
var wv := Vector3.ZERO                     # smoothed world velocity
var base := Vector3.ZERO
var plant: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var from: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var swing: Array[float] = [-1.0, -1.0]     # -1 planted, else 0..1 through the step
var dur: Array[float] = [.3, .3]
var fyaw: Array[float] = [0.0, 0.0]
var fyaw0: Array[float] = [0.0, 0.0]
var moving := false
var aim_at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # where each swinging foot will land
# hanging
var grip := Vector3.ZERO
var grip_was := Vector3.ZERO
var bob1 := Vector3.ZERO
var vel1 := Vector3.ZERO
var bob2 := Vector3.ZERO
var vel2 := Vector3.ZERO
var slip := Vector3.ZERO
var struggle := 0.0
# dead
var sim: PhysicalBoneSimulator3D
var smooth := Settle.new()
var bones := {}
var thrown := 0.0
var bowled: Array[Clockman] = []          # whom he has already knocked over on his way
var ember := false
var lying := false                         # at rest: no work at all
var beat := randi() % 4
var owed := 0.0                            # time not yet shown in his pose
# coming apart (Gore.cut)
var gone := 0                              # bit per part that is off, see parts.gd
var wounds: Array[Vector4] = [Vector4.ZERO, Vector4.ZERO, Vector4.ZERO, Vector4.ZERO]
var wound_i := 0
var kit := {}                              # what this model can lose: Lean.kept
var bleed := -1.0                          # seconds left with a limb off
var writhe := 0.0                          # on the ground, not quite gone
var speed_was := Vector3.ZERO
var slap := 0.0
var slid := Vector3.ZERO
var pooled := false
# look
var lens := 0.0
var flash := 0.0
var shown := Vector2(-9, -9)
var muzzle := Vector3.ZERO

func _ready() -> void:
	_kind()
	hp = full
	if not asleep: game.men.append(self)
	collision_layer = 4
	collision_mask = 1 | 4 | 8
	floor_max_angle = deg_to_rad(62)          # lets the round foot of the capsule roll over the kerb
	floor_snap_length = .25
	shape.shape = CapsuleShape3D.new()
	add_child(shape)
	var scene := _model()
	model = scene.instantiate()
	model.top_level = true
	model.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(model)
	Mats.apply(model)
	sk = model.find_children("*", "Skeleton3D", true, false)[0]
	body.setup(sk)
	shape.shape.radius = .30 + girth
	shape.shape.height = 1.85 * body.tall
	shape.position.y = .93 * body.tall
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		meshes.append(m)
	Lean.dress(model, scene.resource_path, meshes)
	kit = Lean.kept.get(scene.resource_path, {})
	_box(ROOM.grow(girth + (body.tall - 1) * 2))
	_dressed()
	process_priority = 20                     # after the player and the limbs, so a held man never trails the claw
	yaw_was = yaw
	base = global_position
	reset_physics_interpolation()
	stand()
	settle()

# ---------------------------------------------------------------- for the other kinds to fill in (see docs/FOES.md)
## Sets the numbers above, before anything is built.
func _kind() -> void: pass
func _model() -> PackedScene:
	for f in files:
		if ResourceLoader.exists(f): return load(f)
	return _next_model()
## The model stands: hang lamps, shields and sounds on him here.
func _dressed() -> void: pass
## Every tick while awake and alive, before anything else.
func _always(_d: float) -> void: pass
## One tick of state ACT. Set mv, face, top; leave with to_state().
func _act(_d: float, _to: Vector3, _dist: float, _toward: Vector3) -> void: to_state(S.FIGHT)
## Arms, chest and head while on his feet. True: done, the gunman's own pose is skipped. c: see _pose.
func _upper(_d: float, _c: Dictionary) -> bool: return false
## A hit is coming: gives back what is left of it. 0 or less: nothing happens to him at all (play the clang here).
func _guard(dmg: float, _dir: Vector3, _at: Vector3, _how: String) -> float: return dmg
## Would this blow be stopped before it reaches him (a shield)? Asked before a killing cut and before the push of a blow.
func blocks(_dir: Vector3, _at: Vector3, _how: String) -> bool: return false
## The Fan goes by, near or not: what he holds out may be cut. True when it was.
func blade(_p: Player) -> bool: return false
## The claw has arrived. False: it does not hold him.
func clasped(_p: Player) -> bool: return true
## What a deadly cut of the Fan takes off him. Empty: as the move itself says.
func parts_at(_move: String) -> String: return ""
## A blow of the Fan has met him: does it also throw him about or off his feet?
func gives_way(_move: String) -> bool: return true
## He has just died (his body is already falling).
func _died(_v: Vector3, _how: String) -> void: pass
func to_state(s: S) -> void:
	state = s
	st = 0

## The space he may fill. Tight, because every light and picture whose space it touches draws him, and its near side decides how fine.
func _box(a: AABB) -> void:
	for m in meshes: m.custom_aabb = a

## Puts both feet under him at once (birth, tests).
func stand() -> void:
	for i in 2:
		plant[i] = _ideal(i, yaw)
		swing[i] = -1.0
		fyaw[i] = yaw

## Already standing as he should when first seen.
func settle() -> void:
	stand()
	for i in 40: _pose(.05)
	stand()

## A man who waits: built while loading, so his entrance costs nothing.
func sleep() -> void:
	model.visible = false
	shape.disabled = true
	process_mode = Node.PROCESS_MODE_DISABLED

func wake() -> void:
	asleep = false
	model.visible = true
	shape.disabled = false
	process_mode = Node.PROCESS_MODE_INHERIT
	game.men.append(self)

func alive() -> bool: return state != S.DEAD
## Can this still come off? The waist also parts when a leg is already gone.
func whole(cut: String) -> bool: return gone & (1 << Parts.CUTS[cut][1][0]) == 0
## Where a bone is now, standing or fallen.
func bone_at(n: String) -> Transform3D:
	if state == S.DEAD and bones.has(n): return bones[n].global_transform * bones[n].body_offset.affine_inverse()
	return sk.global_transform * sk.get_bone_global_pose(body.id[n])
func fighting() -> bool: return state >= S.FIGHT and state != S.DEAD
func forward() -> Vector3: return Vector3(-sin(yaw), 0, -cos(yaw))
func middle() -> Vector3:
	if state == S.DEAD and bones.has("chest"): return bones.chest.global_position
	return model.global_transform * (Vector3(0, 1.25, 0) + body.hip)
func head_pos() -> Vector3: return bone_at("head") * Vector3(0, .14, 0)

# ---------------------------------------------------------------- mind
func _physics_process(d: float) -> void:
	yaw_was = yaw
	if state == S.DEAD:
		_fallen(d)
		return
	if state == S.HELD:
		_bleeds(d)
		return
	st += d
	cool -= d
	if _bleeds(d): return
	if alert_in > 0:
		alert_in -= d
		if alert_in <= 0: alert(false)
	if not dummy: _senses(d)
	_always(d)
	if state >= S.HELD: return
	mv = Vector3.ZERO
	face = yaw
	top = walk
	var to := player.global_position - global_position
	to.y = 0
	var dist := to.length()
	var toward := to / maxf(dist, .01)
	match state:
		S.PATROL:
			if wait > 0: wait -= d
			elif route.size() > 0:
				var r := route[leg] - global_position
				r.y = 0
				if r.length() < .4:
					leg = (leg + 1) % route.size()
					wait = randf_range(1.2, 3.0)
				else:
					mv = _go(route[leg])
					face = atan2(-mv.x, -mv.z)
		S.SUSPECT:
			var r := look - global_position
			r.y = 0
			face = atan2(-r.x, -r.z) if r.length() > .5 else yaw
			if st > 1.6 and r.length() > 2.0:
				mv = _go(look)
				if not knows: face = atan2(-mv.x, -mv.z)
			elif st > 1.6: face = yaw + sin(st * 1.3) * .03
			if st > 9 or (st > 4 and r.length() < 2.0):
				state = S.PATROL
				st = 0
				wait = .6
				seen = 0
		S.FIGHT: _fight(d, to, dist, toward)
		S.STRIKE: _strike(d, to, dist, toward)
		S.ACT: _act(d, to, dist, toward)
		S.STUN:
			lens = 0
			if st > stunned:
				state = S.FIGHT
				st = 0
				lost = 0
				cool = 1.0
	# turning is a damped spring: it starts and stops softly
	var turn := 9.0 if state >= S.FIGHT else 5.0
	yaw_v += (angle_difference(yaw, face) * turn * turn - yaw_v * 2 * turn) * d
	yaw_v = clampf(yaw_v, -7, 7)
	yaw += yaw_v * d
	var go := mv.limit_length(1) * top
	for o in game.men:
		if o != self and o.state < S.HELD:
			var v := global_position - o.global_position
			v.y = 0
			var l := v.length()
			if l < 1.5 and l > .01: go += v / l * (1.5 - l) * 2
	var hv := Vector3(velocity.x, 0, velocity.z).move_toward(go, (13 if state != S.STUN else 9) * d)
	velocity = Vector3(hv.x, velocity.y - 18 * d if not is_on_floor() else -.5, hv.z)
	move_and_slide()

## Awake and after you.
func _fight(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	top = press if dist < 9 else run
	if knows:
		last = player.global_position
		lost = 0
	else: lost += d
	face = atan2(-to.x, -to.z) if knows else atan2(global_position.x - last.x, global_position.z - last.z)
	var tok := game.may_press(self)
	if aiming > 0:
		aiming -= d
		lens = 1.0 - aiming / AIM_TIME
		if dist > 3 and tok: mv = toward * .35
		if aiming <= 0:
			burst = 3
			cool = 0
	elif burst > 0:
		lens = 1.0
		if cool <= 0:
			_fire()
			burst -= 1
			cool = .13 if burst > 0 else randf_range(1.6, 2.8)
	else:
		lens = maxf(0, lens - d * 4)
		var near := near_you if tok else near_wait
		var side := Vector3(toward.z, 0, -toward.x) * strafe
		if not knows:
			if _flat(last - global_position) > 1.0:
				mv = _go(last)
				if not clear: face = atan2(-mv.x, -mv.z)
		elif dist > near:
			mv = _go(player.global_position)
			if dist < 8: mv = (mv + side * .45).normalized()
		elif dist < near - .7 and not tok: mv = -toward * .5 + side * .5
		elif not tok: mv = side * .35
		if randf() < d * .5: strafe = -strafe
		if clear and dist < strike_at and tok and player.hp > 0 and game.may_strike():
			state = S.STRIKE
			st = 0
			struck = false
			Fx.play("notice", global_position, -10)
		elif shoots and knows and cool <= 0 and dist > 2.6 and dist < 22 and game.may_shoot(self):
			aiming = AIM_TIME
			Fx.play("charge", middle(), -8)
		elif cool <= 0: cool = .4
	if lost > 5: lose_him()

## The blow at close quarters.
func _strike(_d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	if st < .44:
		face = atan2(-to.x, -to.z)
		if dist > 1.25: mv = toward * .5
	elif st < .58:
		mv = forward()
		top = 3.6
	if st > .52 and not struck:
		struck = true
		game.struck = game.time
		if dist < strike_at + .1 and toward.dot(forward()) > .5 and player.hp > 0:
			player.hurt(strike_damage, global_position)
			Fx.play("hit", player.global_position, -2)
	if st > 1.15:
		state = S.FIGHT
		st = 0
		cool = maxf(cool, .7)

## A limb is off: he staggers a few seconds more. True when it is over.
func _bleeds(d: float) -> bool:
	if bleed < 0: return false
	bleed -= d
	if bleed > 0: return false
	die(velocity * .5 + forward() * .6, "bled")
	return true

func _flat(v: Vector3) -> float: return Vector2(v.x, v.z).length()

func _go(p: Vector3) -> Vector3:
	path_t -= get_physics_process_delta_time()
	if path_t <= 0 or path_i >= path.size():
		path_t = .4
		path_i = 0
		path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, global_position, p, true)
	while path_i < path.size() and _flat(path[path_i] - global_position) < .45: path_i += 1
	var v := (path[path_i] if path_i < path.size() else p) - global_position
	v.y = 0
	return v.normalized()

func _senses(d: float) -> void:
	think -= d
	if think <= 0:
		think = .08
		var eye := player.eye()
		var h := head_pos()
		clear = h.distance_to(eye) < 30 and get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(h, eye, 1)).is_empty()
		var to := eye - h
		var dist := to.length()
		var front := to.dot(forward()) / dist
		var hidden := player.light < .18 and player.flare <= 0
		var near := sees_dark * (.7 if player.crouch else 1.0)
		knows = clear and player.hp > 0 and (dist < near or not hidden) and (front > .2 or state >= S.FIGHT)
		rate = -.18
		if clear and dist < 26 and front > .45:
			if dist < 2.6: rate = 2.0
			elif hidden: rate = .9 * (1.15 - dist / near) if dist < near else -.10      # the dark hides you beyond a few steps
			else: rate = lerpf(.25, .95, player.light) * clampf(1.25 - dist / 24, .15, 1.0) * (.55 if player.crouch else 1.0)
		elif dist < 5 and player.noise > .5: rate = .7
	if state >= S.FIGHT or player.hp <= 0: return
	seen = clampf(seen + rate * d, 0, 1)
	if seen > .35 and state == S.PATROL: suspect(player.global_position)
	if state == S.SUSPECT and rate > 0:
		look = player.global_position
		st = minf(st, 3)
	if seen >= 1: alert(true)

func suspect(p: Vector3) -> void:
	if state >= S.FIGHT: return
	look = p
	if state == S.PATROL:
		state = S.SUSPECT
		st = 0
		Fx.play("notice", head_pos(), -4)

func alert(first: bool) -> void:
	if state >= S.FIGHT: return
	state = S.FIGHT
	st = 0
	seen = 1
	lost = 0
	alert_in = -1
	last = player.global_position
	cool = randf_range(.9, 1.8)
	if first:
		Fx.play("alert", head_pos(), -5)
		game.on_alert(self)

## You slipped away in the dark: he searches where he saw you last.
func lose_him() -> void:
	state = S.SUSPECT
	st = 0
	seen = .4
	lens = 0
	look = last
	game.on_lost()

func _fire() -> void:
	var at := player.eye() + Vector3(0, -.25, 0)
	var to := (at - muzzle).normalized()
	var sp := .030 if player.light > .2 else .07
	if player.velocity.length() > 3: sp += .02
	to = (to + Vector3(randfn(0, sp), randfn(0, sp * .7), randfn(0, sp))).normalized()
	# the ray starts at his chest so a barrel poking through a wall cannot shoot through it
	var q := PhysicsRayQueryParameters3D.create(middle(), muzzle + to * 40, 1 | 2 | 8)
	var h := get_world_3d().direct_space_state.intersect_ray(q)
	var end := muzzle + to * 40
	var shield: Clockman = player.holding if player.holding is Clockman else null
	if h and h.collider == player and shield and Geometry3D.get_closest_point_to_segment(shield.middle(), muzzle, h.position).distance_to(shield.middle()) < .42:
		end = shield.middle()                 # the man you hold up takes it for you
		shield.hurt(15, to, end, "shield")
	elif h:
		end = h.position
		if h.collider == player: player.hurt(SHOT_DAMAGE, global_position)
		else:
			Fx.burst(end, h.normal, 5, Color("ffca70"), 3, .6, .3)
			if h.collider is Prop: h.collider.shot(end, to)
	Fx.tracer(muzzle, end, false)
	Fx.light(muzzle, Color("ffb050"), 4, 6)
	Fx.play("eshot", muzzle, -3 - muzzle.distance_to(at) * .1)
	Fx.burst(muzzle, to, 3, Color("ffe0a0"), 4, .7, .12)
	body.impulse(Vector3(1.6, 0, 0), -(model.global_basis.inverse() * to) * .6)

# ---------------------------------------------------------------- being hit
func hurt(dmg: float, dir: Vector3, at: Vector3, how: String) -> void:
	if state == S.DEAD: return
	dmg = _guard(dmg, dir, at, how)
	if dmg <= 0: return
	hp -= dmg
	flash = .13
	var stands := firm > 0 and hp > 0 and state != S.HELD and dmg < full * firm       # too heavy to be thrown out of step
	if not stands:
		aiming = 0
		burst = 0
		lens = 0
	var l := model.global_basis.inverse() * dir
	var hard := how != "gun"
	body.impulse(Vector3(-l.z * 7, l.x * 5, -l.x * 5) * (1.5 if hard else 1.0), Vector3(l.x, -.15, l.z) * (2.2 if hard else 1.2))
	velocity += Vector3(dir.x, 0, dir.z) * (5.0 if how == "slash" else 1.8 if how == "gun" else 3.6) * (1 - firm * .8)
	if how in ["gun", "head", "shield", "held"]: Fx.burst(at, -dir, 3, Color("ffb648") if how != "head" else Color("fff0d0"), 4)
	Gore.wound(self, at, dir, how)
	if hp <= 0:
		var v := dir * (4.6 if how == "slash" else 5.5 if how == "prop" else 3.0) + Vector3.UP * 1.0
		var off := _loses(dir, at, how)
		fell = how
		if off != "": Gore.cut(self, off, dir.cross(Vector3.UP), dir)
		die(v, how)                            # does nothing if the cut has already ended him
	elif bleed >= 0: pass
	elif stands: game.on_alert(self)
	elif state != S.HELD:
		state = S.STUN
		st = 0
		stunned = .8 if hard else .38
		game.on_alert(self)

var fell := ""                             # what the last blow was, for the count

## A killing blow may take something off: from above the head or an arm, low a leg, across whatever is on that side.
func _loses(dir: Vector3, at: Vector3, how: String) -> String:
	var low := at.y - (global_position.y if state != S.HELD else model.global_position.y)
	var side := "R" if (at - middle()).dot(model.global_basis.x) - dir.dot(model.global_basis.x) * .25 > 0 else "L"
	var x := randf()
	if how == "head": return "head"
	if gone or how in ["gun", "shield", "held", "bled", "test", "throw"]: return ""
	if how == "slash" and player and player.has_method("_part_of"): return ""      # the move itself has chosen (player.gd)
	if how == "prop": return "arm" + side if x < .18 else ""
	if how in ["sweep", "low"] or low < .80: return "leg" + side
	if how in ["chop", "slam"] or dir.y < -.45: return "head" if x < .45 else "arm" + side if x < .85 else "waist"
	if how in ["thrust", "pierce"]: return ""
	return "arm" + side if x < .38 else "head" if x < .60 else "waist" if x < .85 else ""

func stun(t: float) -> void:
	if state >= S.HELD or bleed >= 0 or firm >= .9: return
	state = S.STUN
	st = 0
	stunned = t
	aiming = 0
	burst = 0
	body.impulse(Vector3(5, 0, 0), Vector3(0, -.8, 1))

func grab(p: Vector3) -> void:
	state = S.HELD
	st = 0
	lens = 0
	aiming = 0
	burst = 0
	shape.disabled = true
	grip = p
	grip_was = p
	vel1 = velocity
	vel2 = velocity
	bob1 = p + Vector3.DOWN * .60
	bob2 = bob1 + Vector3.DOWN * .60
	slip = model.global_position - (p - model.global_basis * Vector3(0, NECK * body.tall, 0))
	game.on_alert(self)

func release(v: Vector3) -> void:
	bleed = -1
	thrown = .9
	die(v, "throw")

# ---------------------------------------------------------------- drawn every frame
func _process(d: float) -> void:
	if flash > 0: flash = maxf(0, flash - d * 6)
	if d > 0:
		match state:
			S.DEAD: pass
			S.HELD: _hang(minf(d, .05))
			_:
				# behind your back or a street's length away nobody can tell every third or second frame from every frame
				owed += d
				beat += 1
				var c := player.cam.global_position
				var v := global_position - c
				var l := v.length()
				var skip := 3 if l > 5 and v.dot(player.cam.global_basis.z) > l * .1 else (2 if l > 30 else 1)
				if beat % skip == 0:
					_pose(minf(owed, .05))
					owed = 0
	_shade()

func _shade() -> void:
	var on := .25 + lens * 2.2 if state != S.DEAD else 0.0
	if absf(on - shown.x) + absf(flash - shown.y) < .004: return
	shown = Vector2(on, flash)
	for m in meshes:
		m.set_instance_shader_parameter("flash", flash)
		m.set_instance_shader_parameter("on", on)

# Two weights on strings below the claw: the trunk, and the legs below that. Real gravity, so he swings heavily.
func _hang(d: float) -> void:
	st += d
	struggle += d * (6.5 if hp > 35 else 2.6)
	var n := ceili(d * 120)
	var h := d / n
	# his bulk goes along with part of the claw's own movement: a heavy swing, not a flag in the wind
	var along := (grip - grip_was) * .45
	bob1 += along
	bob2 += along
	for k in n:
		var a := grip_was.lerp(grip, float(k + 1) / n)
		vel1 = (vel1 + Vector3.DOWN * 9.8 * h) * exp(-2.2 * h)
		var o := bob1
		bob1 = _string(a, bob1 + vel1 * h, .60, Vector3.DOWN, .74)
		vel1 = ((bob1 - o) / h).limit_length(9)
		vel2 = (vel2 + Vector3.DOWN * 9.8 * h) * exp(-2.6 * h)
		o = bob2
		bob2 = _string(bob1, bob2 + vel2 * h, .60, (bob1 - a).normalized(), .70)
		vel2 = ((bob2 - o) / h).limit_length(9)
	grip_was = grip
	slip *= exp(-9 * d)
	var to := player.global_position - grip
	yaw = lerp_angle(yaw, atan2(-to.x, -to.z), 1 - exp(-4 * d))
	yaw_was = yaw
	var up := (grip - bob1).normalized()
	var B := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, yaw)
	model.global_transform = Transform3D(B, grip - B * Vector3(0, NECK * body.tall, 0) + slip)
	global_position = grip + Vector3.DOWN * NECK * body.tall
	var s := sin(struggle)
	var c := cos(struggle * .83)
	var leg_dir := B.inverse() * (bob2 - bob1).normalized()
	_give(d)
	body.springs(d)
	body.glide("two", 0.0, 7, d)
	body.knee_out = lerpf(body.knee_out, .25, 1 - exp(-8 * d))
	body.glide("hip", Vector3(s * .02, .0, .04), 9, d)
	body.glide("hip_rot", Vector3(.14 + c * .05 - leg_dir.z * .5, s * .16, s * .07 + leg_dir.x * .5), 9, d)
	body.glide("chest_rot", Vector3(.08 + s * .04, -s * .10, -s * .04), 9, d)
	body.glide("head_rot", Vector3(-.16 + c * .10, s * .3, .10), 8, d)
	body.glide("hand_l", Vector3(-.13 + s * .02, 1.58 + c * .02, -.22), 10, d)
	body.glide("fing_l", Vector3(.35, .9, -.1), 10, d)
	body.glide("hand_r", Vector3(.46 + c * .05, 1.02 + s * .09, -.05 + c * .12), 7, d)
	body.glide("gun_dir", Vector3(.2 + s * .2, -1, -.25 + c * .25), 7, d)
	body.glide("gun_top", Vector3(0, -.2, -1), 7, d)
	for i in 2:
		var q := struggle * .9 + i * PI
		var g := Vector3(-.13 if i == 0 else .13, .96, .04) + leg_dir * .80 + Vector3(0, .02 + maxf(0, sin(q)) * .18, .04 + sin(q + .9) * .20)
		body.foot[i] = body.foot[i].lerp(g, 1 - exp(-9 * d))
		body.foot_pitch[i] = lerpf(body.foot_pitch[i], -.65 + sin(q) * .2, 1 - exp(-9 * d))
		body.foot_yaw[i] = lerpf(body.foot_yaw[i], 0, 1 - exp(-9 * d))
	body.apply()

## What the limbs pull at gives way (Gore.strain sets it every frame); let go, it springs back.
var strained := 0.0
func _give(d: float) -> void:
	strained -= d
	if strained > 0 or body.tug.is_empty(): return
	for n: String in body.tug.keys():
		body.tug[n] *= exp(-12 * d)
		if body.tug[n].length() < .002: body.tug.erase(n)

## Keeps a weight at the string's length and inside a cone around an axis (cosine limit).
func _string(a: Vector3, p: Vector3, length: float, axis: Vector3, least: float) -> Vector3:
	var u := (p - a).normalized()
	var c := u.dot(axis)
	if c < least:
		var s := (u - axis * c)
		s = s.normalized() if s.length_squared() > 1e-8 else Vector3.RIGHT
		u = axis * least + s * sqrt(1 - least * least)
	return a + u * length

# ---------------------------------------------------------------- pose while on his feet
func _ideal(i: int, y: float) -> Vector3:
	var x := (-.145 if i == 0 else .145) * body.tall + (girth * .5 if i == 1 else -girth * .5)
	var z := 0.0
	if state >= S.FIGHT:
		x *= 1.25
		z = (-.13 if i == 0 else .15) * (1 - clampf(spd * .6, 0, .8))
	var p := base + Basis(Vector3.UP, y) * Vector3(x, 0, z - .11)
	p.y = Game.ground(p)
	return p

## Feet are locked to the street while they carry him, and swing to where he will be when they land.
func _feet(d: float, y: float, vb: Basis) -> void:
	moving = spd > (.25 if moving else .45)
	var run := clampf((spd - 1.6) / 1.8, 0, 1)
	var stance := lerpf(.60, .35, run)
	var T := lerpf(.94, .57, clampf((spd - .6) / 3.0, 0, 1)) * quick
	var before := phase
	if moving: phase = fposmod(phase + d / T, 1.0)
	for i in 2:
		var ideal := _ideal(i, y)
		if swing[i] < 0:
			var off := _flat(plant[i] - ideal)
			var go := off > .75
			if moving: go = go or fposmod(before + i * .5, 1.0) > fposmod(phase + i * .5, 1.0)
			elif swing[1 - i] < 0: go = go or off > .14 or absf(angle_difference(fyaw[i], y)) > .5
			if go:
				swing[i] = 0.0
				from[i] = plant[i]
				fyaw0[i] = fyaw[i]
				dur[i] = (1 - stance) * T if moving else .32
				aim_at[i] = ideal + wv * dur[i]
		var pitch := 0.0
		var up := 0.0
		if swing[i] >= 0:
			swing[i] = minf(1.0, swing[i] + d / dur[i])
			var q := swing[i]
			var e := q * q * (3 - 2 * q)
			var land := ideal + wv * ((1 - q) * dur[i] + (stance * T * .5 if moving else 0.0))
			land = aim_at[i].lerp(land, 1 - exp(-25 * d))
			land.y = Game.ground(land)
			aim_at[i] = land
			plant[i] = from[i].lerp(land, e)
			var big := clampf(_flat(land - from[i]) * 1.6, .25, 1.0)
			up = sin(q * PI) * lerpf(.07, .17, run) * big + absf(land.y - from[i].y) * sin(q * PI) * .7
			pitch = lerpf(-.75, .28, smoothstep(.15, .95, q)) * big * sin(minf(1, q * 1.2 + .25) * PI * .5)
			if q > .9: pitch *= 1 - (q - .9) * 5
			fyaw[i] = lerp_angle(fyaw0[i], y, e)
			if q >= 1:
				swing[i] = -1.0
				if moving: Fx.play("step%d" % (randi() % 4), plant[i], -17 + run * 5 + step_db)
		else:
			# the heel comes up as the hips pass over the foot
			var back := (vb.inverse() * (plant[i] - ideal)).z
			pitch = -clampf((back - .08) * 2.2, 0, .90)
		body.foot_pitch[i] = lerpf(body.foot_pitch[i], pitch, 1 - exp(-22 * d))
		var fb := Basis(Vector3.UP, fyaw[i]) * Basis(Vector3.RIGHT, body.foot_pitch[i])
		var ankle := plant[i] + Vector3.UP * (up + .03) - fb * BALL
		body.foot[i] = vb.inverse() * (ankle - base)
		body.foot_yaw[i] = angle_difference(y, fyaw[i])

## The lowest the hips may be so that both legs reach the ground they stand on; a landing foot counts in gradually.
func _reach() -> float:
	var need := 9.0
	var hr := Basis.from_euler(body.hip_rot + body.kick * .25)
	for i in 2:
		var o := hr * Vector3(-.12 if i == 0 else .12, -.02, 0)
		var x := Vector2(body.foot[i].x - o.x - body.hip.x - body.push.x, body.foot[i].z - o.z - body.hip.z - body.push.z)
		var y: float = body.foot[i].y + sqrt(maxf(.09, LEG * LEG * body.tall * body.tall - x.length_squared())) - .98 * body.tall - o.y - body.push.y
		if swing[i] >= 0: y += (1 - smoothstep(.35, 1.0, swing[i])) * .30
		need = minf(need, y)
	return maxf(need, -.34)

func _pose(d: float) -> void:
	var y := lerp_angle(yaw_was, yaw, Engine.get_physics_interpolation_fraction())
	var p := get_global_transform_interpolated().origin
	base = Vector3(p.x, lerpf(base.y, p.y, 1 - exp(-12 * d)), p.z)
	var B := Basis(Vector3.UP, y)
	model.global_transform = Transform3D(B, base)
	var inv := B.inverse()
	var was := wv
	wv = wv.lerp(Vector3(velocity.x, 0, velocity.z), 1 - exp(-14 * d))
	spd = wv.length()
	var acc := inv * ((wv - was) / d).limit_length(10)
	var lv := inv * wv
	_feet(d, y, B)
	var run := clampf((spd - 1.6) / 1.8, 0, 1)
	var amp := clampf(spd, 0, 1)
	var w := phase * TAU
	var br := sin(st * 1.7) * .5 + .5
	var crouch := (-.055 if state >= S.FIGHT else -.015) - .045 * amp
	var hy := crouch - run * .04 + cos(w * 2 - lerpf(.6, 2.1, run)) * -(.014 + run * .020) * amp
	var lean_x := clampf(lv.z * .030 + acc.z * .014, -.30, .30)     # forward is minus: leans into the run
	var lean_z := clampf(-lv.x * .022 - acc.x * .010, -.2, .2)
	body.springs(d)
	body.knee_out = .14 + girth * .5
	body.glide("two", 1.0 if gone & 12 == 0 else 0.0, 10, d)
	if gone & 12:                             # one arm: the other holds the gun low, or the stump
		body.glide("hand_l", Vector3(-.05, 1.22 + sin(st * 9) * .02, -.24) if gone & 8 else Vector3(-.3, .95, 0), 9, d)
		body.glide("fing_l", Vector3(.9, .4, 0), 9, d)
	body.glide("hip_rot", Vector3(lean_x * .5, sin(w) * .12 * amp, sin(w) * .035 * amp + lean_z * .5), 12, d)
	var swing_arm := sin(w) * amp
	var pit := 0.0
	if state in [S.FIGHT, S.STUN]:
		var t := inv * (player.eye() - Vector3(0, .25, 0) - (base + Vector3.UP * 1.40))
		pit = clampf(atan2(t.y, Vector2(t.x, t.z).length()), -.7, .7)
	if _upper(d, {"w": w, "amp": amp, "run": run, "lean_x": lean_x, "lean_z": lean_z, "pit": pit, "br": br, "hy": hy, "arm": swing_arm}): pass
	elif state == S.STRIKE:
		var a := smoothstep(0, .40, st)
		var b := smoothstep(.44, .54, st)
		var c := smoothstep(.68, 1.1, st)
		body.glide("hip", Vector3(0, -.06 * a - .07 * b + .08 * c, .04 * a - .10 * b + .06 * c), 20, d)
		body.glide("chest_rot", Vector3(.16 * a - .50 * b + .30 * c, -.70 * a + 1.25 * b - .85 * c, 0), 26, d)
		body.glide("head_rot", Vector3(-.05, .1, 0), 12, d)
		var hand := Vector3(.30, 1.52, .04).lerp(Vector3(-.02, 1.36, -.48), b).lerp(Vector3(.15, 1.30, -.24), c)
		body.glide("hand_r", Vector3(.15, 1.34, -.22).lerp(hand, a), 26, d)
		body.glide("gun_dir", Vector3(-.2, .55, -.8).lerp(Vector3(-.85, .5, .35), b).lerp(Vector3(0, 0, -1), c), 22, d)
		body.glide("gun_top", Vector3(.2, .8, .5).lerp(Vector3(-.3, .6, -.7), b).lerp(Vector3.UP, c), 22, d)
	else:
		body.glide("hip", Vector3(-sin(w) * .024 * amp, hy, 0), 16, d)
		if state in [S.FIGHT, S.STUN]:
			var ready := maxf(clampf((AIM_TIME - aiming) * 5, 0, 1) if aiming > 0 else (1.0 if burst > 0 else .0), .45)
			var rd := Vector3(0, sin(pit), -cos(pit))
			body.glide("chest_rot", Vector3(-.12 + lean_x + pit * .4 + br * .02, -.34 - swing_arm * .06, lean_z), 10, d)
			body.glide("head_rot", Vector3(pit * .8 - .04, -.04, -.08 * ready), 10, d)
			body.glide("hand_r", Vector3(.15, lerpf(1.18, 1.375, ready) + br * .008 + cos(w * 2) * .012 * amp, -.20), 11, d)
			body.glide("gun_dir", (rd + Vector3(-.05, -.40 * (1 - ready), 0)).normalized(), 12, d)
			body.glide("gun_top", Vector3(0, 1, .05), 12, d)
		elif state == S.SUSPECT:
			body.glide("chest_rot", Vector3(-.10 + lean_x, -.25, lean_z), 7, d)
			body.glide("head_rot", Vector3(.0, sin(st * 1.6) * .30, .10), 6, d)
			body.glide("hand_r", Vector3(.17, 1.20, -.20), 7, d)
			body.glide("gun_dir", Vector3(-.12, -.38, -.9), 7, d)
			body.glide("gun_top", Vector3(0, 1, -.3), 7, d)
		else:
			body.glide("chest_rot", Vector3(-.03 + lean_x + br * .02, -swing_arm * .13, -swing_arm * .02 + lean_z), 9, d)
			body.glide("head_rot", Vector3(-.04, sin(st * .55) * .35 * (1.0 if wait > 0 else .35), 0), 5, d)
			body.glide("hand_r", Vector3(.20, 1.02 + cos(w * 2) * .012 * amp, -.17), 7, d)
			body.glide("gun_dir", Vector3(-.62, -.48, -.45), 7, d)
			body.glide("gun_top", Vector3(-.2, .5, -.8), 7, d)
	body.glide("drop", minf(0, _reach() - body.hip.y), 20, d)
	body.apply()
	var hr := sk.global_transform * sk.get_bone_global_pose(body.id.handR)
	muzzle = hr.origin + B * (body.gun_dir.normalized() * .74 + body.gun_top.normalized() * .07)

# ---------------------------------------------------------------- dead weight: the engine's own physics
# bone: thickness, length, weight, swing and twist limits in degrees
const FLESH := {"hips": [.15, .12, 16., 0, 0], "chest": [.17, .24, 20., 22, 18], "head": [.12, .24, 5., 32, 30], "armL": [.06, .30, 3., 72, 30], "armR": [.06, .30, 3., 72, 30],
	"foreL": [.05, .28, 2.5, 60, 12], "foreR": [.05, .28, 3.5, 60, 12], "thighL": [.08, .44, 8., 50, 15], "thighR": [.08, .44, 8., 50, 15], "shinL": [.065, .42, 5., 48, 6], "shinR": [.065, .42, 5., 48, 6]}

## The bones that carry weight, of the parts still there, leading bone first.
func _left() -> Array[String]:
	var out: Array[String] = []
	for n: String in FLESH:
		if not gone >> Parts.OF[n] & 1: out.append(n)
	return out

## A falling body from some of the bones. Built only when needed: the living cost nothing extra. The first bone leads.
static func rag(on: Skeleton3D, names: Array[String], tall := 1.0, thick := 0.0, heavy := 1.0) -> Array:
	var s := PhysicalBoneSimulator3D.new()
	var all := {}
	on.add_child(s)
	for n in names:
		var f: Array = FLESH[n].duplicate()
		f[0] += thick * (.8 if n in ["hips", "chest"] else .25)
		f[1] *= tall
		f[2] *= heavy
		var p := PhysicalBone3D.new()
		p.name = "P" + n
		p.bone_name = n
		var c := CollisionShape3D.new()
		c.shape = CapsuleShape3D.new()
		c.shape.radius = f[0]
		c.shape.height = maxf(f[1] + f[0] * .8, f[0] * 2.05)
		p.add_child(c)
		p.body_offset = Transform3D(Basis.IDENTITY, Vector3(0, f[1] * .5, 0))
		p.mass = f[2]
		p.joint_offset = Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(0, -f[1] * .5, 0))
		if n != names[0]:
			p.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			p.set("joint_constraints/swing_span", f[3])
			p.set("joint_constraints/twist_span", f[4])
		p.collision_layer = 32
		p.collision_mask = 1 | 2
		p.linear_damp = .1
		p.angular_damp = 2.5
		p.friction = .9
		p.bounce = 0
		p.can_sleep = true
		s.add_child(p)
		all[n] = p
	s.physical_bones_start_simulation()
	return [s, all]

## Lets him fall, or what is left of him: also used again when a fallen man loses something more.
func _ragdoll() -> void:
	var v := {}
	if sim:
		_lie(false)
		smooth.place(sk)
		for n: String in bones: v[n] = [bones[n].linear_velocity, bones[n].angular_velocity]
		sk.remove_child(smooth)
		smooth.free()
		sk.remove_child(sim)
		sim.free()
		smooth = Settle.new()
	var r := rag(sk, _left(), body.tall, girth, weight)
	sim = r[0]
	bones = r[1]
	for n: String in bones:
		smooth.add(bones[n], body.id[n])
		if v.has(n):
			bones[n].linear_velocity = v[n][0]
			bones[n].angular_velocity = v[n][1]
	smooth.lead(sk)
	sk.add_child(smooth)
	_wrap()

func die(v: Vector3, how: String) -> void:
	if state == S.DEAD: return
	state = S.DEAD
	st = 0
	hp = 0
	lens = 0
	flash = .15
	shape.set_deferred("disabled", true)
	collision_layer = 0
	bleed = -1
	body.tug.clear()
	Fx.play("dial" if how == "head" else "hit", middle(), -3)
	if how == "head": Fx.burst(head_pos(), -v.normalized(), 12, Color("fff0d0"), 5, 1.2)
	_ragdoll()
	slid = middle()
	for n: String in bones:
		bones[n].linear_velocity = v * (1.15 if n in ["chest", "head"] else .9) + Vector3(randf_range(-.4, .4), 0, randf_range(-.4, .4))
		bones[n].angular_velocity = Vector3.UP.cross(v) * .25
	game.men.erase(self)
	game.fallen.append(self)
	_died(v, how)
	game.on_kill(self, how)

func _exit_tree() -> void:
	if not smooth.is_inside_tree(): smooth.free()

func shove(at: Vector3, dir: Vector3) -> void:
	var best: PhysicalBone3D = bones.chest
	for b: PhysicalBone3D in bones.values():
		if b.global_position.distance_to(at) < best.global_position.distance_to(at): best = b
	best.apply_central_impulse(dir * 26)

## The space round a falling man, a little ahead of him.
func _wrap() -> void:
	var inv := model.global_transform.affine_inverse()
	var a := AABB(inv * bones.chest.global_position, Vector3.ZERO)
	for b: PhysicalBone3D in bones.values(): a = a.expand(inv * b.global_position)
	_box(a.grow(1.0 + minf(bones.chest.linear_velocity.length() * .07, 1.2)))

## Lying still, he is a statue: nothing is computed for him and his shadow stays as drawn, until something moves him.
func _lie(yes: bool) -> void:
	if lying == yes: return
	lying = yes
	if yes:
		_wrap()
		sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
		smooth.place(sk)
	else:
		smooth.fresh()
		sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE

func _fallen(d: float) -> void:
	st += d
	beat += 1
	if lying:
		if beat % 4 == 0 and not PhysicsServer3D.body_get_state(bones.chest.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING): _lie(false)
		return
	smooth.step()
	if beat % 4 == 0: _wrap()
	_mess(d)
	if thrown > 0:
		thrown -= d
		var v: Vector3 = bones.chest.linear_velocity
		var c := middle()
		for o: Clockman in game.men.duplicate():      # he takes everyone along whom he meets
			var m := o.middle()
			if o not in bowled and Geometry3D.get_closest_point_to_segment(m, c - v * d, c).distance_to(m) < 1.0:
				bowled.append(o)
				o.hurt(75, v.normalized(), m, "prop")
				Fx.play("hit", c, 0)
		for p in game.props:
			if p.kind == "Crate" and p.global_position.distance_to(c) < .8: p.smash(v.normalized())
		if st > .1 and v.length() < 4:
			Fx.play("hit", c, -2)
			thrown = 0
	if writhe <= 0 and not ember and (st > 2.5 or st > .7 and bones.chest.linear_velocity.length() < 1.2):
		ember = true
		game.drop_ember(middle())
	if ember and thrown <= 0 and pooled and smooth.still > 20 and PhysicsServer3D.body_get_state(bones.chest.get_rid(), PhysicsServer3D.BODY_STATE_SLEEPING): _lie(true)

## What a falling, sliding, lying body leaves behind.
func _mess(d: float) -> void:
	var v: Vector3 = bones.chest.linear_velocity
	var c := middle()
	slap -= d
	if slap <= 0 and st > .05 and speed_was.length() > 4.2 and (speed_was - v).length() > 2.8:
		slap = .35
		Gore.slap(c, speed_was, clampf(speed_was.length() * .12, .5, 1.5))
	speed_was = speed_was.lerp(v, .5)
	if v.length() > .7 and c.y - Game.ground(c) < .42:
		if _flat(c - slid) > .30:
			Gore.smear(slid, c)
			slid = c
	elif c.y - Game.ground(c) >= .42: slid = c
	if not pooled and st > .8 and v.length() < .5:
		pooled = true
		var at := c
		if gone & 1: at = bone_at("chest") * Vector3(0, .24, 0)
		Gore.pool(at, 1.0 if gone == 0 else 1.35)
	if writhe > 0:                             # not quite gone: claws at the street, arches, kicks with what is left
		writhe -= d
		if beat % 9 == 0:
			var k := minf(writhe, 1.0) * sin(writhe * 7)
			for n: String in ["foreL", "foreR", "shinL", "shinR", "head"]:
				if bones.has(n): bones[n].apply_central_impulse((bones[n].global_basis.y * .5 + Vector3.UP * .7) * k * bones[n].mass * randf_range(.4, 1.1))
			bones.chest.apply_central_impulse(Vector3.UP * absf(k) * 9)
