extends Node3D
## Checks glazier, bulwark and lineman by numbers, or takes pictures of their poses.
##   godot --headless --fixed-fps 60 --path game res://foe_test_a.tscn -- --lab [--foe=glazier] [--shots[=pose,...]]
var g: Game
var p: Player
var shots := false
var only: PackedStringArray = []
var cam := Camera3D.new()

func _ready() -> void:
	g = Game.new()
	add_child(g)
	p = g.player
	for c in g.get_children():
		if c.get_script() and String(c.get_script().resource_path).ends_with("lab.gd"): c.queue_free()
	var foes: PackedStringArray = ["glazier", "bulwark", "lineman"]
	var tests: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foe="): foes = a.get_slice("=", 1).split(",")
		if a.begins_with("--shots"): shots = true
		if a.begins_with("--shots="): only = a.get_slice("=", 1).split(",")
		if a.begins_with("--do="): tests = a.get_slice("=", 1).split(",")
	add_child(cam)
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 40
	if shots: Auto.draw(g, false)
	await ticks(30)
	for f in foes:
		if shots: await _pictures(f)
		else:
			for m: String in ["walks", "comes"] + {"clockman": [], "glazier": ["beam", "flare", "lamp", "bare"], "bulwark": ["shield", "round", "shove", "claw", "heavy", "club"], "lineman": ["poke", "sweep", "pole", "claw_l", "stick_l"]}[f] + ["held", "cuts", "dies"] + (["drop"] if "drop" in tests else []):
				if tests.is_empty() or m in tests: await call("_" + m, f)
	print("TEST end")
	get_tree().quit()

func ticks(n: int) -> void:
	for i in n: await get_tree().process_frame

func say(f: String, t: String) -> void: print("TEST %-8s %s" % [f, t])

## Clean street, you at a dark spot, him before you.
func fresh(f: String, dist: float, awake := true, lamps := false) -> Clockman:
	for m in g.men.duplicate(): m.queue_free()
	for m in g.fallen.duplicate(): m.queue_free()
	g.men.clear()
	g.fallen.clear()
	for l in g.street.lamps: l.alive = lamps
	p.holding = null
	p.reach = null
	p.tear = -1
	p.slash_t = -1
	p.charge = -1
	p.throw_t = 0
	p.clasp_cd = 0
	p.hp = 100
	p.ammo = 6
	p.gloam = 20
	p.bot = {}
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(1.6 if shots else 0.0, .02, -14)
	p.yaw = 0
	p.pitch = 0
	p.reset_physics_interpolation()
	p.limbs.snap()
	Glazier.last_flare = -99
	g.struck = -9
	var at := Vector3(1.6 if shots else 0.0, .02, -14 - dist)
	var e := g.spawn([[at.x, at.z]], false, f)
	e.yaw = PI
	e.yaw_was = PI
	e.wait = 99
	e.global_position = at
	e.base = at
	e.reset_physics_interpolation()
	if e is Glazier: e.way = Vector3.BACK
	e.settle()
	await ticks(3)
	if awake: e.alert(false)
	return e

func face(e: Clockman, up := 0.0) -> void:
	if not is_instance_valid(e) or p.holding == e: return
	var v := e.middle() + Vector3.UP * up - p.eye()
	p.yaw = atan2(-v.x, -v.z)
	p.pitch = atan2(v.y, Vector2(v.x, v.z).length())

func gap(e: Clockman) -> float: return Vector2(e.global_position.x - p.global_position.x, e.global_position.z - p.global_position.z).length()

# ---------------------------------------------------------------- walking: feet, knees, elbows
func _walks(f: String) -> void:
	for way: String in ["patrol", "fight"]:
		var e := await fresh(f, 14, way == "fight")
		if way == "patrol":
			p.hp = 0.0001
			p.global_position = Vector3(3, .02, 0)
			e.wait = .2
			e.route = [Vector3(1.5, 0, -34), Vector3(-1.5, 0, -28)] as Array[Vector3]
		var was: Array[bool] = [false, false]
		var ball: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
		var slide := 0.0
		var sum := 0.0
		var n := 0
		var reach := 0.0
		var hop := 0.0
		var head := Vector3.ZERO
		var miss := 0.0
		var from := e.global_position
		var worst := ""
		for i in 420:
			face(e)
			if way == "fight": p.hp = 100
			await ticks(1)
			var X := e.sk.global_transform
			var h := X * e.sk.get_bone_global_pose(e.body.id.head).origin
			if i > 5: hop = maxf(hop, h.distance_to(head))
			head = h
			for j in 2:
				var s := "L" if j == 0 else "R"
				var foot: Transform3D = X * e.sk.get_bone_global_pose(e.body.id["foot" + s])
				var b: Vector3 = foot.origin + X.basis * (e.sk.get_bone_global_pose(e.body.id["foot" + s]).basis * e.body.rest["foot" + s].basis.inverse()) * Clockman.BALL
				var on: bool = e.swing[j] < 0
				if on and was[j]:
					var m := Vector2(b.x - ball[j].x, b.z - ball[j].z).length()
					if m > slide: worst = "%s %.2f s, %.1f m/s" % [Clockman.S.keys()[e.state] + (" " + e.get("doing") if e.get("doing") else ""), e.st, e.spd]
					slide = maxf(slide, m)
					sum += m
					n += 1
				ball[j] = b
				was[j] = on
			var hand := e.sk.get_bone_global_pose(e.body.id.handR).origin
			var off := hand.distance_to(e.body.hand_r * e.body.tall + e.body.push * .8)
			reach = maxf(reach, off)
			miss += off / 420
		say(f, "%s: foot slide max %.1f mm, mean %.2f mm; head moves at most %.0f mm a frame; right hand misses its place by up to %.0f mm (mean %.0f); worst foot in %s; %.1f m along; tall %.2f" % [way, slide * 1000, sum * 1000 / maxi(1, n), hop * 1000, reach * 1000, miss * 1000, worst, from.distance_to(e.global_position), e.body.tall])

func _comes(f: String) -> void:
	var e := await fresh(f, 14, false, true)
	p.global_position.z = -10
	var t0 := g.time
	var seen := -1.0
	var best := 99.0
	var at := -1.0
	var low := 100.0
	while g.time - t0 < 22:
		face(e)
		await ticks(1)
		if seen < 0 and e.fighting(): seen = g.time - t0
		if gap(e) < best - .02:
			best = gap(e)
			at = g.time - t0
		low = minf(low, p.hp)
	say(f, "under a lamp, 18 m off: sure after %.1f s, nearest %.1f m after %.1f s, you lost %.0f health in 22 s, he is %s" % [seen, best, at, 100 - low, Clockman.S.keys()[e.state]])

## Seconds between the start of a state/action and the damage; how often it lands when you stand or do something.
func _duel(f: String, dist: float, secs: float, act: Callable, start: Callable) -> Dictionary:
	var e := await fresh(f, dist)
	var out := {"tries": 0, "hits": 0, "warn": 99.0, "dmg": 0.0, "moved": 0.0, "e": e}
	var was := false
	var t0 := 0.0
	var beg := g.time
	var from := Vector3.ZERO
	while g.time - beg < secs and is_instance_valid(e) and e.alive():
		p.hp = 100
		p.bot = {}
		face(e)
		act.call(e, g.time - beg)
		await ticks(1)
		var now: bool = start.call(e)
		if now and not was:
			out.tries += 1
			t0 = g.time
			from = p.global_position
		was = now
		if p.hp < 99.9:
			out.hits += 1
			out.dmg = 100 - p.hp
			out.warn = minf(out.warn, g.time - t0)
			var a := p.global_position
			for i in 60:
				face(e)
				p.bot = {}
				await ticks(1)
				out.moved = maxf(out.moved, a.distance_to(p.global_position))
			was = start.call(e)
	return out

func strafe(e: Clockman, t: float, every := 1.6) -> void:
	p.bot.move = Vector2(1 if fmod(t, every * 2) < every else -1, 0)

func tell(f: String, what: String, r: Dictionary) -> void:
	say(f, "%s: %d tries, %d land%s" % [what, r.tries, r.hits, "" if r.hits == 0 else ", %.2f s after the start, %.0f damage, you are moved %.1f m" % [r.warn, r.dmg, r.moved]])

func press(k: String, on := 1, after := 40, e: Clockman = null, up := 0.0) -> void:
	for i in on + after:
		if e: face(e, up)
		p.bot = {k: true} if i < on else {}
		await ticks(1)

# ---------------------------------------------------------------- glazier
func _beam(f: String) -> void:
	var e: Glazier = await fresh(f, 7)
	await ticks(40)
	var a := p.light
	e.lit = false
	await ticks(20)
	say(f, "in his beam at 7 m you are lit %.2f, with the lamp off %.2f (hidden below .18)" % [a, p.light])
	e.lit = true
	p.global_position = Vector3(3.2, .15, -14)
	e.set_physics_process(false)
	await ticks(20)
	say(f, "3.2 m beside the beam: %.2f" % p.light)
	e.set_physics_process(true)

func _flare(f: String) -> void:
	for how: String in ["standing", "strafing at a walk", "sneaking sideways", "looking away"]:
		var e: Glazier = await fresh(f, 7)
		var t0 := g.time
		var first := -1.0
		var steady := -1.0
		var white := 0.0
		var blind := 0.0
		var d0 := 99.0
		var d1 := 0.0
		while g.time - t0 < 14:
			p.bot = {}
			face(e)
			if how == "looking away": p.yaw += PI * .7
			if how.begins_with("straf"): strafe(e, g.time - t0)
			if how.begins_with("sneak"):
				strafe(e, g.time - t0)
				p.bot.crouch = true
			await ticks(1)
			if e.burn > 0 and steady < 0: steady = g.time - t0
			if e.flares == 1 and first < 0: first = g.time - t0
			white = maxf(white, g.hud.white)
			if g.hud.white > .25: blind += 1 / 60.0
			if g.time - t0 > 3:
				d0 = minf(d0, gap(e))
				d1 = maxf(d1, gap(e))
		say(f, "%s: %d flares in 14 s, first after %.2f s (%.2f s of steady aim), whitest %.2f, seen white %.2f s in all; he stays %.1f to %.1f m away" % [how, e.flares, first, first - steady, white, blind, d0, d1])

func _lamp(f: String) -> void:
	var e: Glazier = await fresh(f, 7)
	await ticks(50)
	var v: Vector3 = e.box.global_position + e.lamp.global_basis * Vector3.ZERO - p.eye()
	p.yaw = atan2(-v.x, -v.z)
	p.pitch = atan2(v.y, Vector2(v.x, v.z).length())
	await ticks(2)
	var hp := e.hp
	p.bot = {"shoot": true}
	await ticks(1)
	p.bot = {}
	await ticks(12)
	say(f, "one shot at the lamp: lit %s, state %s, health %.0f of %.0f, you are lit %.2f, beams left %d" % [e.lit, Clockman.S.keys()[e.state], e.hp, hp, p.light, g.beams.size()])
	e = await fresh(f, 1.9)
	e.cool = 9
	await ticks(10)
	await press("fan", 1, 30, e)
	say(f, "one slash from the front: lit %s, state %s, health %.0f" % [e.lit, Clockman.S.keys()[e.state], e.hp])

func _bare(f: String) -> void:
	var e: Glazier = await fresh(f, 4)
	e.shatter(Vector3.FORWARD)
	var t0 := g.time
	var far := 0.0
	var near := 99.0
	while g.time - t0 < 16:
		face(e)
		await ticks(1)
		if g.time - t0 < 6: far = maxf(far, gap(e))
		elif g.time - t0 > 6: near = minf(near, gap(e))
	say(f, "without his lamp: backs away to %.1f m, later comes to %.1f m, you lost %.0f health in 16 s" % [far, near, 100 - p.hp])

# ---------------------------------------------------------------- bulwark
func _shield(f: String) -> void:
	for how: String in ["front", "side", "back", "head", "feet"]:
		var e: Bulwark = await fresh(f, 5)
		await ticks(30)
		e.set_physics_process(false)
		if how == "side": p.global_position = e.global_position + e.forward().rotated(Vector3.UP, PI / 2) * 4
		if how == "back": p.global_position = e.global_position - e.forward() * 4
		for i in 3:
			p.reset_physics_interpolation()
			face(e, .55 if how == "head" else -1.05 if how == "feet" else 0.0)
			await ticks(20)
			p.bot = {"shoot": true}
			await ticks(1)
			p.bot = {}
		await ticks(3)
		say(f, "three shots, %s: health %.0f of %.0f, marks %d" % [how, e.hp, e.full, e.marks.size()])
	for how: String in ["left", "right", "over", "low", "thrust"]:
		var e: Bulwark = await fresh(f, 2.0)
		e.cool = 9
		await ticks(14)
		var hp := e.hp
		if how == "low": p.crouch = true
		p.cut = how
		p._start(how)
		for i in 40:
			face(e, -.6 if how == "low" else 0.0)
			p.bot = {"crouch": how == "low"}
			await ticks(1)
		say(f, "slash %s from the front: health %.0f of %.0f, state %s, limbs lost %d" % [how, e.hp, hp, Clockman.S.keys()[e.state], e.gone])
	var e: Bulwark = await fresh(f, 2.0)
	e.cool = 9
	e.hp = 20
	await ticks(14)
	p._start("left")
	await ticks(40)
	say(f, "nearly dead, slashed from the front: alive %s" % e.alive())

func _round(f: String) -> void:
	var e: Bulwark = await fresh(f, 3)
	await ticks(30)
	e.cool = 99
	for run: bool in [false, true]:
		var t0 := g.time
		var open := -1.0
		while g.time - t0 < 6 and open < 0:
			face(e)
			p.bot = {"move": Vector2(1, -.35 if run else -.12), "run": run}
			await ticks(1)
			if (p.global_position - e.global_position).normalized().dot(e.forward()) < .2: open = g.time - t0
		say(f, "%s round him: you are past his shield after %.1f s, %.1f m from him" % ["running" if run else "walking", open, gap(e)])
		p.bot = {}
		p.velocity = Vector3.ZERO
		p.global_position = e.global_position + e.forward() * 3
		await ticks(150)

func _strikes(e: Clockman) -> bool: return e.state == Clockman.S.STRIKE
func _still(_e: Clockman, _t: float) -> void: pass
func _shove(f: String) -> void:
	tell(f, "shove, you stand", await _duel(f, 4, 14, _still, _strikes))
	for x: float in [-1.0, 1.0]:
		tell(f, "shove, you strafe %s" % ("left" if x < 0 else "right"), await _duel(f, 4, 14, func(e: Clockman, _t: float) -> void: p.bot.move = Vector2(x if e.state == Clockman.S.STRIKE else 0.0, 0), _strikes))
	tell(f, "shove, you step back", await _duel(f, 4, 14, func(e: Clockman, _t: float) -> void: p.bot.move = Vector2(0, 1 if e.state == Clockman.S.STRIKE else 0), _strikes))

func _claw(f: String) -> void:
	var e: Bulwark = await fresh(f, 4)
	await ticks(30)
	e.cool = 9
	await press("clasp", 1, 40, e)
	var k: Prop = p.holding if p.holding is Prop else null
	say(f, "claw from the front: you hold %s of %.0f kg, his shield %s, state %s, health %.0f" % [k.kind if k else str(p.holding), k.mass if k else 0.0, "gone" if e.shield == null else "still on", Clockman.S.keys()[e.state], e.hp])
	await ticks(20)
	# their bullets stop on it
	var o := g.spawn([[0, -24]], false, "clockman")
	o.global_position = e.global_position - e.forward() * 6
	o.alert(false)
	o.cool = 99
	o.yaw = PI
	await ticks(20)
	o.set_physics_process(false)
	await ticks(40)
	p.hp = 100
	for i in 12:
		face(o)
		o._fire()
		await ticks(6)
	say(f, "twelve bullets while you hold it up: you lost %.0f health" % (100 - p.hp))
	e.global_position = Vector3(3.5, .1, -30)
	o.global_position.x = 1.8
	p.global_position.x = 1.8
	p.reset_physics_interpolation()
	face(o)
	await ticks(40)
	face(o)
	var d := gap(o)
	p.bot = {"clasp": true}
	await ticks(1)
	p.bot = {}
	var v := 0.0
	for i in 50:
		await ticks(1)
		if is_instance_valid(k):
			v = maxf(v, k.linear_velocity.length())
			if "trace" in OS.get_cmdline_user_args() and i % 3 == 0: print(i, " ", k.global_position, " v ", k.linear_velocity, " hot ", k.hot, " front ", -k.global_basis.z, " touches ", k.get_colliding_bodies().map(func(b: Node) -> String: return str(b.get("kind"), " ", b.global_position)))
	say(f, "shield thrown at a Clockman %.1f m off: %.1f m/s, he is %s" % [d, v, Clockman.S.keys()[o.state] + " with %.0f health" % o.hp])
	e = await fresh(f, 4)
	await ticks(20)
	e.set_physics_process(false)
	p.global_position = e.global_position - e.forward() * 3
	p.reset_physics_interpolation()
	await ticks(5)
	await press("clasp", 1, 40, e)
	say(f, "claw from behind: you hold %s, shield %s" % ["him" if p.holding == e else str(p.holding), "dropped" if e.shield == null else "still on"])

func _heavy(f: String) -> void:
	for what: String in ["TinA", "Crate", "Crate", "Crate", "Bin", "man"]:
		var e: Bulwark = await fresh(f, 6)
		await ticks(20)
		e.cool = 9
		var q: Node3D
		if what == "man":
			var o := g.spawn([[0, -15.5]], false, "clockman")
			await ticks(3)
			o.grab(p.eye() + Vector3(0, 0, -1.2))
			await ticks(3)
			o.release((e.middle() - o.middle()).normalized() * 18)
		else:
			q = Prop.make(what, Vector3(0, 1.3, -15.2), g)
			await ticks(2)
			q.take()
			q.let_go()
			q.hot = 2
			q.linear_velocity = (e.middle() - q.global_position).normalized() * Prop.pace(q.mass)
		var down := false
		for i in 60:
			await ticks(1)
			down = down or p.tops.size() > 0
		say(f, "thrown %s: health %.0f, knocked over %s, state %s" % [what, e.hp, down, Clockman.S.keys()[e.state]])

func _club(f: String) -> void:
	for how: String in ["stand", "strafe"]:
		var r := await _duel(f, 3, 16, func(e: Clockman, t: float) -> void:
			if e.shield: e._drop_shield(Vector3.ZERO)
			if how == "strafe": strafe(e, t), _strikes)
		tell(f, "club, you %s" % how, r)

# ---------------------------------------------------------------- lineman
func _poke(f: String) -> void:
	var on := func(e: Clockman) -> bool: return e.state == Clockman.S.ACT and e.doing == "poke"
	var off := func(e: Clockman) -> void:
		if e.state == Clockman.S.FIGHT and e.cool < .3:
			p.global_position = e.global_position + e.forward() * 3.2
			p.global_position.y = .05
	tell(f, "poke, you stand", await _duel(f, 5, 24, func(e: Clockman, _t: float) -> void: off.call(e), on))
	tell(f, "poke, you strafe", await _duel(f, 5, 24, func(e: Clockman, t: float) -> void:
		off.call(e)
		if on.call(e): strafe(e, 0.0), on))
	var e: Lineman = await fresh(f, 3.2)
	e.cool = 0
	# a wall between you and him while he hauls
	var w := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = Vector3(4, .9, .2)
	w.add_child(c)
	g.add_child(w)
	w.position = Vector3(0, .45, -14.8)
	for i in 240:
		face(e)
		await ticks(1)
		if "trace" in OS.get_cmdline_user_args() and e.st > .55: print(e.doing, " %.2f" % e.st, " hook ", e.hook(), " he ", e.global_position, " v ", e.velocity, " open ", e._open())
		if e.doing == "locked": break
	say(f, "hauled against a low wall .8 m before you (caught %d of %d): you end %.2f m from its middle" % [e.hits.poke, e.tries.poke, p.global_position.z - w.position.z])
	w.queue_free()

func _sweep(f: String) -> void:
	var on := func(e: Clockman) -> bool: return e.state == Clockman.S.ACT and e.doing == "sweep"
	var close := func(e: Clockman) -> void:
		if e.state == Clockman.S.FIGHT and e.cool < .3:
			p.global_position = e.global_position + e.forward() * 2.4
			p.global_position.y = .05
	tell(f, "sweep, you stand", await _duel(f, 2.4, 20, func(e: Clockman, _t: float) -> void: close.call(e), on))
	tell(f, "sweep, you strafe", await _duel(f, 2.4, 20, func(e: Clockman, t: float) -> void:
		close.call(e)
		if on.call(e): p.bot.move = Vector2(1, 0), on))
	tell(f, "sweep, you jump", await _duel(f, 2.4, 20, func(e: Clockman, _t: float) -> void:
		close.call(e)
		p.bot.jump = on.call(e) and e.st > Lineman.DRAW - .12 and e.st < Lineman.DRAW - .05, on))
	tell(f, "sweep, you step back", await _duel(f, 2.4, 20, func(e: Clockman, _t: float) -> void:
		close.call(e)
		if on.call(e): p.bot.move = Vector2(0, 1), on))
	tell(f, "sweep, you go in close", await _duel(f, 2.4, 20, func(e: Clockman, _t: float) -> void:
		close.call(e)
		if on.call(e): p.bot = {"move": Vector2(0, -1), "run": true}, on))

func _pole(f: String) -> void:
	var e: Lineman = await fresh(f, 3.3)
	e.cool = 0
	for i in 200:
		face(e)
		p.hp = 100
		await ticks(1)
		if e.doing == "locked": break
	p.global_position = e.global_position + e.forward() * 3.4
	p.velocity = Vector3.ZERO
	p.reset_physics_interpolation()
	face(e)
	await ticks(2)
	p._start("over")
	await ticks(40)
	say(f, "slash at the pole he has reached out, he is %.1f m away: only a stick left %s, health %.0f, loose things %d" % [gap(e), e.stick, e.hp, _loose()])

func _claw_l(f: String) -> void:
	for when: String in ["ready", "locked", "inside", "behind"]:
		var e: Lineman = await fresh(f, 4.2 if when != "inside" else 2.0)
		e.cool = 99
		await ticks(20)
		if when == "locked":
			e._begin("poke")
			while e.doing != "locked":
				face(e)
				await ticks(1)
		if when == "inside":
			e.set_physics_process(false)
			p.global_position = e.global_position + e.forward() * 2
			p.reset_physics_interpolation()
			face(e)
			await ticks(4)
		if when == "behind":
			e.set_physics_process(false)
			p.global_position = e.global_position - e.forward() * 3.5
			p.reset_physics_interpolation()
			face(e)
			await ticks(4)
		await press("clasp", 1, 30, e)
		say(f, "claw, he is %s at %.1f m: %s, state %s" % [when, 0.0 if p.holding == e else gap(e), "held" if p.holding == e else "struck aside", Clockman.S.keys()[e.state]])

func _stick_l(f: String) -> void:
	for how: String in ["stand", "strafe"]:
		tell(f, "stick, you %s" % how, await _duel(f, 3, 14, func(e: Clockman, t: float) -> void:
			if not e.stick: e._cut_pole(Vector3.RIGHT, e.hook())
			if how == "strafe": strafe(e, t), _strikes))

# ---------------------------------------------------------------- what every one must bear
func _held(f: String) -> void:
	var e := await fresh(f, 3)
	e.stun(3)
	await ticks(20)
	await press("clasp", 1, 60, e)
	var held := p.holding == e
	var reach := 0.0
	for i in 60:
		p.yaw = sin(i / 20.0) * .8
		await ticks(1)
		if e.state == Clockman.S.HELD: reach = maxf(reach, e.bone_at("chest").origin.distance_to(p.eye()))
	p.yaw = 0
	p.bot = {"clasp": true}
	await ticks(1)
	p.bot = {}
	await ticks(120)
	say(f, "stunned and grabbed: held %s, chest at most %.1f m from your eyes; thrown: state %s, %.1f m away" % [held, reach, Clockman.S.keys()[e.state], gap(e) if not e.bones.is_empty() == false else e.middle().distance_to(p.global_position)])
	e = await fresh(f, 3)
	e.stun(3)
	await ticks(20)
	await press("clasp", 1, 40, e)
	p.bot = {"fan": true}
	await ticks(1)
	p.bot = {}
	await ticks(100)
	say(f, "torn: state %s, parts off %d" % [Clockman.S.keys()[e.state], e.gone])

func _cuts(f: String) -> void:
	for how: String in ["head", "armL", "armR", "legL", "waist"]:
		var e := await fresh(f, 4)
		await ticks(20)
		var ok := Gore.cut(e, how, Vector3.UP, Vector3(.3, .2, -1))
		await ticks(90)
		say(f, "cut %s: %s, state %s, hp %.0f" % [how, ok, Clockman.S.keys()[e.state], e.hp])

func _loose() -> int:
	var n := 0
	for c in g.loose.get_children(): n += int(c is FoeParts.Loose and not c.is_queued_for_deletion())
	return n

func _dies(f: String) -> void:
	for c in g.loose.get_children():
		if c is FoeParts.Loose: c.queue_free()
	var e := await fresh(f, 5)
	await ticks(30)
	var lights := g.loose.find_children("*", "Light3D", true, false).size()
	e.hurt(999, Vector3.FORWARD, e.middle(), "test")
	await ticks(400)
	if not e.lying: await ticks(700)
	say(f, "dead: lights %d -> %d, beams %d, targets left on him %d, collision %d, loose things %d, at rest %s, lowest %.2f" % [lights, g.loose.find_children("*", "Light3D", true, false).size(), g.beams.size(), e.find_children("*", "Area3D", true, false).size(), e.collision_layer, _loose(), e.lying, e.middle().y])
	for c in g.loose.get_children():
		if c is FoeParts.Loose: say(f, "   lies: %s at %.2f m height, at rest %s" % [c.get_child(1).name, c.global_position.y, c.sleeping or c.freeze])

# ---------------------------------------------------------------- pictures
const POSES := {
	"glazier": ["patrol", "fight", "hot", "flare", "broken", "bare", "held", "eyes"],
	"bulwark": ["patrol", "fight", "shove", "shove_out", "robbed", "club", "club_down", "marks", "held", "eyes"],
	"lineman": ["patrol", "fight", "poke", "poke_out", "haul", "locked", "sweep", "sweep_out", "stick", "held", "eyes"]}
func _until(e: Clockman, what: Callable, most := 400) -> void:
	for i in most:
		if what.call(): return
		face(e)
		p.hp = 100
		await ticks(1)
	print("never came to it")

func _pictures(f: String) -> void:
	g.hud.visible = false
	for n: String in POSES[f]:
		if not only.is_empty() and not n in only: continue
		var lone := n == "patrol"
		var e := await fresh(f, 14 if lone else {"glazier": 3.0 if n == "held" else 6.5, "bulwark": 3.0, "lineman": 3.4}[f], not lone, true)
		for c in g.loose.get_children():
			if c is FoeParts.Loose or c is Prop and c.kind == "Shield": c.queue_free()
		e.cool = 99 if n in ["fight", "marks", "eyes"] else 0
		match n:
			"patrol":
				p.hp = 0.0001
				p.global_position = Vector3(3, .02, 0)
				e.global_position = Vector3(1, .02, -25)
				e.wait = 0
				e.route = [Vector3(-1, 0, -14), Vector3(1, 0, -25)] as Array[Vector3]
				await ticks(110)
			"fight", "eyes": await ticks(70)
			"hot": await _until(e, func() -> bool: return e.burn > 1.0)
			"flare": await _until(e, func() -> bool: return e.flares > 0)
			"broken", "bare":
				await ticks(40)
				e.shatter(Vector3.FORWARD)
				await ticks(20 if n == "broken" else 150)
			"held":
				e.stun(3)
				await ticks(10)
				await press("clasp", 1, 70, e)
			"shove", "club":
				if n == "club": e._drop_shield(Vector3.RIGHT * 3)
				await _until(e, func() -> bool: return e.state == Clockman.S.STRIKE and e.st > .44)
			"shove_out", "club_down":
				if n == "club_down": e._drop_shield(Vector3.RIGHT * 3)
				await _until(e, func() -> bool: return e.state == Clockman.S.STRIKE and e.st > .66)
			"robbed":
				await ticks(20)
				await press("clasp", 1, 40, e)
			"marks":
				for i in 5:
					await ticks(18)
					p.bot = {"shoot": true}
					face(e, randf_range(-.5, .5))
					p.yaw += randf_range(-.06, .06)
					p.ammo = 6
					await ticks(1)
					p.bot = {}
				p._start("left")
				await ticks(30)
			"poke", "poke_out", "haul", "locked", "sweep", "sweep_out":
				await ticks(20)
				if n.begins_with("sweep"): p.global_position = e.global_position + e.forward() * 2.3
				else: p.global_position = e.global_position + e.forward() * 3.2
				e._begin("sweep" if n.begins_with("sweep") else "poke")
				if n == "locked": p.global_position += e.forward() * 3
				await _until(e, func() -> bool: return e.st > .52 if n in ["poke", "sweep"] else e.st > .70 if n == "poke_out" else e.st > .80 if n == "sweep_out" else e.doing == n and e.st > .22)
			"stick":
				await ticks(20)
				e._cut_pole(Vector3.RIGHT, e.hook())
				await _until(e, func() -> bool: return e.state == Clockman.S.STRIKE and e.st > .42)
		if n in ["held", "eyes", "robbed", "flare"]: await _snap(f, n + "_eyes", null)
		if n in ["eyes"]: continue
		await _snap(f, n, e)
		if n in ["patrol", "fight", "hot", "shove", "poke", "sweep", "club"]: await _snap(f, n + "_10m", e, 10)

func _snap(f: String, n: String, e: Clockman, far := 3.4) -> void:
	p.visible = e == null
	if e == null: p.cam.current = true
	else:
		cam.current = true
		cam.fov = 40 if far < 5 else 45
		var y := e.yaw if e.state != Clockman.S.HELD else p.yaw + PI
		var way := Vector3(-sin(y), 0, -cos(y)).rotated(Vector3.UP, .65 if far < 5 else .30)
		var c := e.global_position + Vector3.UP * (1.05 if far < 5 else 1.2)
		cam.look_at_from_position(c + way * far + Vector3.UP * .4, c)
		g.street.mirror.follow(cam)
	Auto.draw(g, true)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	Auto.draw(g, false)
	get_viewport().get_texture().get_image().save_png("/home/user/light-out-2/review/tmp/fa_%s_%s.png" % [f, n])
	p.visible = true
	p.cam.current = true

func _drop(f: String) -> void:
	var e := await fresh(f, 5)
	await ticks(30)
	e.hurt(999, Vector3.FORWARD, e.middle(), "test")
	for i in 60:
		await ticks(1)
		for c in g.loose.get_children():
			if c is FoeParts.Loose and i % 4 == 0: print(i, " ", c.get_child(1).name, " ", c.global_position, " v ", c.linear_velocity, " contacts ", c.get_colliding_bodies())
