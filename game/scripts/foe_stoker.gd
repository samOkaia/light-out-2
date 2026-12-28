class_name Stoker extends "res://scripts/foe_hands.gd"
## The boiler. Nothing staggers him and the claw slips off, until his own charge has run him into a wall or a post:
## then the boiler door hangs open for three seconds, every hit counts double, and the claw takes his heart out.
const SMASH := .98                         # seconds until the fists come down
const PAWS := 1.10                         # seconds he announces the charge
const LOCKS := .82                         # after this he no longer turns with you
const RUNS := 8.4                          # metres
const SPEED := 8.6
const OPEN := 3.1
const HEAT := 1.7
const IRON := .65                          # share of a blow that gets through the closed front
var open := false
var door := 0.0                            # how far it hangs open
var door_at := Transform3D.IDENTITY
var hinge := Vector3.ZERO
var grate: OmniLight3D
var shine: MeshInstance3D
var clouds: Array[GPUParticles3D] = []
var charge_in := 2.5
var way := Vector3.ZERO
var from_at := Vector3.ZERO
var stopped := 0.0
var slipped := -9.0
var heart := false

func _kind() -> void:
	kind = "stoker"
	files = ["res://assets/cast/stoker.glb"]
	full = 420.0
	walk = 1.15
	press = 2.3
	run = 3.0
	near_you = 1.9
	near_wait = 3.6
	strike_at = 0.0
	shoots = false
	firm = 1.0
	girth = .15
	flies = .6
	stays = .5
	weight = 1.9
	step_db = 6.0
	quick = 1.22

func _dressed() -> void:
	var t := body.tall
	var real := t > 1.08                       # his own model, not a stand-in
	var z := -.365 if real else -.235 - girth * .55
	var y := 1.37 if real else 1.30 * t
	var g := hold("BoilerDoor", "chest", Transform3D(Basis.IDENTITY, Vector3(0, y, z)))
	hold("Fire", "chest", Transform3D(Basis.IDENTITY, Vector3(0, y, z + .055)))
	door_at = g.transform
	var box := Kit.room(g)
	hinge = Vector3(box.position.x, box.get_center().y, 0)
	grate = glow(g.get_parent(), sk.get_bone_global_rest(body.id.chest).affine_inverse() * Vector3(0, y, z - .22), "ff8a30", HEAT, 5.5)
	shine = Kit.star(.9, "ff7a20")
	grate.add_child(shine)
	shine.position = Vector3(0, 0, .12)
	for x in [-1.0, 1.0]:
		var p := Kit.steam(9, .55, 1.0, 1.2)
		g.get_parent().add_child(p)
		p.position = sk.get_bone_global_rest(body.id.chest).affine_inverse() * Vector3(x * .24, 1.55 * t, .12)
		clouds.append(p)

func gives_way(_m: String) -> bool: return false

func _always(d: float) -> void:
	charge_in -= d
	if open and state != S.STUN: _shuts()
	if footfall():
		Fx.play("stomp", global_position, -7 if state < S.FIGHT else -3)
		thump(.16, 11)
	var pant := .5 + .5 * sin(game.time * 2.1)
	var want := HEAT * (.75 + .35 * pant)
	if state == S.STRIKE and doing in ["paws", "charge"]: want = HEAT * 2.6
	elif state == S.STRIKE: want = HEAT * 1.5
	elif open: want = HEAT * (2.2 + .8 * sin(game.time * 17))
	grate.light_energy = lerpf(grate.light_energy, want, 1 - exp(-8 * d))
	power[0] = grate.light_energy
	shine.scale = Vector3.ONE * clampf(grate.light_energy / HEAT * .55, .4, 1.25)
	lens = clampf(grate.light_energy / HEAT * .4, 0, 1)

func _process(d: float) -> void:
	super(d)
	door = lerpf(door, 1.0 if open else 0.0, 1 - exp(-(9 if open else 14) * d))
	var g := thing("BoilerDoor")
	if g and not heart: g.transform = door_at * Transform3D(Basis.IDENTITY, hinge) * Transform3D(Basis(UP, door * (2.0 + .12 * sin(game.time * 9))), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -hinge)
	if state == S.DEAD and not clouds.is_empty() and st > 2.0:
		for p in clouds: p.queue_free()
		clouds.clear()

func _fight(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	if knows and clear and player.hp > 0 and game.may_strike():
		if dist < 2.35 and game.may_press(self):
			start(S.STRIKE, "smash")
			Fx.play("steam", middle(), -7)
			return
		if charge_in <= 0 and dist > 4.2 and dist < 10.5 and _lane(toward):
			start(S.STRIKE, "paws")
			Fx.play("steam", middle(), 0)
			Fx.play("charge", middle(), -6)
			return
	super(d, to, dist, toward)

## No other man stands right before him.
func _lane(toward: Vector3) -> bool:
	for o in game.men:
		var v := o.global_position - global_position
		if o != self and v.length() < 3 and v.normalized().dot(toward) > .85: return false
	return true

func _strike(d: float, to: Vector3, dist: float, toward: Vector3) -> void:
	match doing:
		"smash":
			if st < SMASH - .32:
				face = atan2(-to.x, -to.z)
				if dist > 1.6: mv = toward * .35
			if not struck and st > SMASH:
				struck = true
				game.struck = game.time
				_cracks()
			if st > 2.0: over()
		"paws":
			if st < LOCKS:
				face = atan2(-to.x, -to.z)
				way = forward()
			if step == 0 and st > .42 or step == 1 and st > .78:      # stamps twice
				step += 1
				Fx.play("stomp", global_position, -1)
				thump(.2, 11)
			if st > PAWS:
				start(S.STRIKE, "charge")
				from_at = global_position
				stopped = 0
				Fx.play("alert", head_pos(), -7)
		"charge": _runs(d)
		"skid":
			velocity = velocity.move_toward(Vector3(0, velocity.y, 0), 12 * d)
			if st > .9:
				over()
				charge_in = randf_range(5.0, 7.0)

func _cracks() -> void:
	var at := global_position + forward() * 1.15
	at.y = Game.ground(at)
	Fx.play("stomp", at, 5)
	Fx.play("wood", at, -7)
	Kit.ring(at, 22, Color("9a948a"), 9, 1.4, .6)
	Fx.burst(at, UP, 10, Color("6a6c78"), 5, 1.5, .6)
	Kit.puff(at + UP * .15, 8, 1.3, 1.0)
	for i in 5:
		var a := Vector3.RIGHT.rotated(UP, i * TAU / 5 + randf_range(-.3, .3))
		Dress.scar(at + a * .55, UP, a, randf_range(.9, 1.4), "stone")
	thump(.75, 10)
	game.shove_props(at, 1.5, forward() * 4)
	var v := (player.global_position - at) * Vector3(1, 0, 1)
	if player.hp > 0 and v.length() < 1.40 and absf(player.global_position.y - at.y) < .7:
		player.hurt(32, global_position)
		player.velocity += forward() * 6

## Straight on. What stands loose in his way flies, stalls fall, and only what is really fixed stops him.
func _runs(_d: float) -> void:
	var gone_by := _flat(global_position - from_at)
	face = atan2(-way.x, -way.z)
	var v := lerpf(3.0, SPEED, clampf(st / .28, 0, 1))
	var real := _flat(get_real_velocity())
	mv = way
	top = v
	velocity.x = way.x * v
	velocity.z = way.z * v
	var c := global_position + UP * .9
	if Engine.get_physics_frames() % 6 == 0: Fx.burst(global_position + UP * .1, -way, 2, Color("8a8074"), 3, 1.0, .4)
	for p: Prop in game.props.duplicate():
		if p.held or p.broken or p.quiet > 0: continue
		var o := p.global_position - c
		var flat := o * Vector3(1, 0, 1)
		if absf(o.y) > 1.3 or flat.length() > .75 + maxf(p.room.x, p.room.z) * .5 + v * .03 or flat.dot(way) < -.1: continue
		p.struck((way + flat.normalized() * .35 + UP * .25).normalized() * v * 1.1, 120)
		p.quiet = .3
	for x: Node in game.dress.fixed.duplicate():
		if x.kind == "Stall" and x.gap(c) < .8: x.struck(x.nearest(c), way * v, 160)
	for o: Clockman in game.men.duplicate():      # his own people are in the way too
		if o == self or o.state >= S.STUN: continue
		var q := (o.global_position - global_position) * Vector3(1, 0, 1)
		if q.length() < 1.2 and q.dot(way) > 0:
			o.hurt(25, (way + q.normalized()).normalized(), o.middle(), "prop")
			if o.alive() and o.state == S.STUN and o.bleed < 0: player.topple(o, way)
	if not struck:
		var q := (player.global_position - global_position) * Vector3(1, 0, 1)
		if player.hp > 0 and q.length() < 1.15 and q.dot(way) > -.1:
			struck = true
			game.struck = game.time
			hits(28)
			var side := (q - way * q.dot(way)).normalized()
			player.velocity = (way * .8 + side * .7).normalized() * 10 + UP * 2.5
			thump(.5, 5)
	# what did he meet in the last step?
	for i in get_slide_collision_count():
		var h := get_slide_collision(i)
		var n := h.get_normal()
		var b := h.get_collider()
		if n.y > .5 or n.dot(way) > -.55 or b == null or h.get_position().y < global_position.y + .32: continue      # a kerb is no wall
		if b is Prop: b.struck(way * v, 160)
		elif b.has_meta("heap"): game.dress.struck(b, h.get_position(), way * v, 160)
		elif b.has_meta("fixed") and b.get_meta("fixed").kind == "Stall": b.get_meta("fixed").struck(h.get_position(), way * v, 160)
		elif b is StaticBody3D:
			if b.has_meta("fixed"): b.get_meta("fixed").struck(h.get_position(), way * v, 160)
			_crash(h.get_position())
			return
	stopped = stopped + get_physics_process_delta_time() if st > .35 and real < 1.5 else 0.0
	if gone_by > RUNS or st > 2.2 or stopped > .4: start(S.STRIKE, "skid")

## Head first into something that does not give: the door springs open.
func _crash(at: Vector3) -> void:
	doing = "open"
	state = S.STUN
	st = 0
	stunned = OPEN
	open = true
	charge_in = 7.0
	velocity = -way * 2.5
	at.y = maxf(at.y, global_position.y + 1.1)
	Fx.play("clang", at, 4)
	Fx.play("stomp", at, 3)
	Fx.play("steam", at, 2)
	Fx.burst(at, -way, 24, Color("ffb050"), 7, .8, .7)
	Kit.puff(at - way * .3, 14, 1.3, 2.2)
	body.impulse(Vector3(7, 0, 2), Vector3(0, -.8, 1.6))
	thump(.7, 14)
	game.on_noise(at, 12)

func _shuts() -> void:
	open = false
	Fx.play("clang", middle(), -5)

func _guard(dmg: float, dir: Vector3, at: Vector3, how: String) -> float:
	if open:
		Fx.burst(middle() + forward() * .4, forward(), 5, Color("ff8a30"), 4, .8, .5)
		return dmg * 2
	if how in ["gun", "slash", "prop"]:
		Fx.play("tin%d" % (randi() % 2) if how == "gun" else "clang", at, -7)
		Fx.burst(at, -dir, 5, Color("ffd9a0"), 5, .5, .3)
		if (dir * Vector3(1, 0, 1)).dot(forward()) < 0: return dmg * IRON
	return dmg

func clasped(p: Player) -> bool:
	if not open:                                 # iron: the claw slides off, and he only sways back a step
		var to := (global_position - p.global_position) * Vector3(1, 0, 1)
		slipped = game.time
		velocity = to.normalized() * 4.2
		var l := model.global_basis.inverse() * to.normalized()
		body.impulse(Vector3(-l.z * 3, 0, 0), Vector3(0, 0, l.z * .8))
		Fx.play("clang", middle(), 0)
		Fx.burst(p.limbs.tip[0], -to.normalized() + UP * .4, 18, Color("ffd9a0"), 6, .6, .4)
		p.limbs.shock(0, Vector3(-.6, .5, 1.6))
		p.lean_v += Vector3(.08, .05, -.10)
		p.clasp_cd = .7
		p.did.clang += 1
		game.on_alert(self)
		alert(false)
		return false
	_heart_out(p)
	return false

## The claw closes on the hot door and takes it, with all that is behind it. It stays in the claw: throw it.
func _heart_out(p: Player) -> void:
	heart = true
	fade = 2.6
	var at := bone_at("chest") * (sk.get_bone_global_rest(body.id.chest).affine_inverse() * Vector3(0, 1.30 * body.tall, -.4))
	if gear.has("BoilerDoor"):
		thing("BoilerDoor").visible = false
		gear.erase("BoilerDoor")
	var q := Prop.make("BoilerDoor", p.limbs.tip[0] + p.limbs.dirs[0] * .3, game)
	q.global_basis = model.global_basis
	p.holding = q
	q.take()
	p.limbs.eye.add_exception(q)
	p.did.tear += 1
	var to := (p.global_position - global_position).normalized()
	Fx.play("shear", at, 2)
	Fx.play("steam", at, 6)
	Fx.play("blast", at, -7)
	Fx.light(at + to * .4, Color("ff9a40"), 14, 9)
	Fx.burst(at, to + UP * .5, 34, Color("ff9a30"), 6, .9, 1.1)
	Fx.burst(at, to, 14, Color("ffd890"), 8, .6, .8)
	Kit.puff(at, 26, 1.8, 2.8)
	fell = "tear"
	p.lean_v += Vector3(-.12, .06, .2)
	game.mark(true)
	game.hitstop(.07)
	die(to * 1.4, "tear")

func _died(v: Vector3, how: String) -> void:
	super(v, how)
	shine.visible = false
	for p in clouds: p.emitting = false
	Kit.puff(middle() + UP * .2, 14, 1.4, 1.8)
	Fx.play("steam", middle(), 0)
	Fx.burst(middle(), UP, 16, Color("ff8a30"), 4, .8, 1.2)

func _upper(d: float, c: Dictionary) -> bool:
	airy = 0
	if state == S.STUN:                          # against the wall, arms hanging, chest open to you
		var a := sin(st * 5) * .05
		var up := smoothstep(OPEN - .5, OPEN, st)
		trunk(c, d, Vector3(lerpf(.30, -.1, up) + a, a * 2, a), Vector3(.35 - .4 * up, a * 3, .2), 7, .14 * (1 - up))
		both(Vector3(.52, 1.02 + a, .06), Vector3(.35, -1, .1), AHEAD, 7, d)
	elif state == S.STRIKE and doing == "smash":
		var up := smoothstep(.05, .62, st)
		var go := smoothstep(SMASH - .13, SMASH, st)
		var end := smoothstep(SMASH + .4, 1.9, st)
		trunk(c, d, Vector3(.34 * up - 1.32 * go + .82 * end, 0, 0), Vector3(-.35 * up + .1 * go, 0, 0), 22, -.03 * up + .24 * go - .18 * end, Vector3(0, 0, .10 * up - .22 * go + .1 * end))
		var hand := Vector3(.40, 1.20, -.30).lerp(Vector3(.10, 2.00, -.04), up).lerp(Vector3(.10, .52, -.72), go).lerp(Vector3(.42, 1.05, -.15), end)
		both(hand, Vector3(-.1, -.4, -1).lerp(Vector3(-.12, 1, -.12), up).lerp(Vector3(-.1, -1, -.45), go), UP.lerp(AHEAD, go), 22, d)
	elif state == S.STRIKE and doing in ["paws", "charge", "skid"]:
		var k := smoothstep(0, .40, st) if doing == "paws" else 1.0
		var end := smoothstep(.2, .8, st) if doing == "skid" else 0.0
		trunk(c, d, Vector3(lerpf(-.12, -.68, k) + .7 * end, 0, sin(st * 21) * .03 * k), Vector3(.05, 0, 0), 11, .20 * k * (1 - end), Vector3(0, 0, .04))
		if doing == "paws":                         # one fist forward, one back, and the foot scrapes the stones
			right(Vector3(.52, .82, .02), Vector3(-.1, -1, -.1), AHEAD, 9, d)
			left(Vector3(-.46, .80, -.48), Vector3(.1, -1, -.35), AHEAD, 9, d)
			var s := smoothstep(.12, .3, st) * (1 - smoothstep(.95, 1.08, st))
			var q := sin(clampf((fposmod(st, .40)) / .40, 0, 1) * PI)
			foot_to(1, (body.foot[1] as Vector3) + Vector3(0, .10 * q, .10 + .16 * q), -.45, s)
			airy = s
		else: both(Vector3(.30, .96, -.72), Vector3(-.75, .1, -.6), UP, 10, d)
	else:
		var f := state >= S.FIGHT
		var roll: float = sin(c.w) * c.amp
		trunk(c, d, Vector3(-.22 if f else -.08, roll * .10, roll * .055), gaze(c), 8, .05 if f else .0, Vector3(-roll * .035, 0, 0))
		swinging(c, d, .47, .45 if f else .25, .8, 7)
	return true

## Hood and boiler are one piece: his head does not come off.
func whole(cut: String) -> bool: return cut != "head" and super(cut)
func parts_at(move: String) -> String: return "waist" if move in ["up", "left", "right"] else ""
