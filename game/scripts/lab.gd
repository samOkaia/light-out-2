extends Node
## Movement check: -- --lab [--do=idle,walk,run,aim,strike,shot,hang,throw,fall] [--strip] [--view=side|eyes]
## Follows head, hands and feet frame by frame and prints how evenly they move. With --strip it also saves pictures.
const ALL := ["idle", "walk", "run", "aim", "strike", "shot", "hang", "throw", "fall"]
const PARTS := ["head", "handL", "handR", "footL", "footR"]
var g: Game
var p: Player
var todo: Array = ALL.duplicate()
var strip := false
var view := "side"
var cam := Camera3D.new()

func _ready() -> void:
	g = get_parent()
	p = g.player
	process_priority = -10
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.fov = 34
	seed(4)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--do="): todo = Array(a.get_slice("=", 1).split(","))
		if a == "--strip": strip = true
		if a.begins_with("--view="): view = a.get_slice("=", 1)
	if strip:
		Auto.draw(g, false)
		g.hud.visible = view == "eyes"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--limbs="):          # the player's own arms and limbs: see limb_review.gd
			var r := LimbReview.new()
			r.g = g
			r.p = p
			r.lab = self
			add_child(r)
			return
	await get_tree().process_frame
	await get_tree().physics_frame
	for t: String in todo:
		if t == "hud": await _hud()
		elif t == "senses": await _senses()
		elif t == "keys": await _keys()
		elif t == "crate": await _crate()
		else: await _run(t)
	get_tree().quit()

func _man(at: Vector3, yaw: float) -> Clockman:
	var e := g.spawn([[at.x, at.z]])
	e.yaw = yaw
	e.yaw_was = yaw
	e.wait = 99
	e.global_position = at
	e.base = at
	e.reset_physics_interpolation()
	e.settle()
	return e

func _run(t: String) -> void:
	p.hp = 100
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(0, .02, -2)
	p.reset_physics_interpolation()
	p.yaw = 0
	p.pitch = 0
	p.bot = {}
	var e: Clockman
	var frames := 240
	var every := 6
	match t:
		"idle": e = _man(Vector3(1.2, 0, -11), PI * .8)
		"walk":
			e = _man(Vector3(-1.5, 0, -14), 0)
			e.wait = .3
			e.route = [Vector3(1.5, 0, -20), Vector3(-1.5, 0, -14)] as Array[Vector3]
			frames = 420
			every = 5
		"run":
			e = _man(Vector3(-.6, 0, -29.5), PI)
			e.alert(false)
			e.cool = 99
			frames = 300
			every = 4
		"aim":
			e = _man(Vector3(1, 0, -9), PI)
			e.alert(false)
			e.cool = .8
			every = 12
		"strike":
			e = _man(Vector3(.2, 0, -3.8), PI)
			e.alert(false)
			e.cool = 99
			frames = 110
			every = 5
		"shot":
			e = _man(Vector3(-1.2, 0, -8), PI)
			frames = 100
			every = 5
		"hang":
			e = _man(Vector3(.3, 0, -6), PI)
			frames = 300
			every = 14
		"throw":
			e = _man(Vector3(.1, 0, -5), PI)
			frames = 330
			every = 7
		"slash":
			e = _man(Vector3(.1, 0, -4.4), PI)
			frames = 60
			every = 2
		"fall":
			e = _man(Vector3(-1.2, 0, -8), PI)
			frames = 300
			every = 6
	var pos := {}
	for n: String in PARTS: pos[n] = PackedVector3Array()
	var slide := 0.0
	var slide_sum := 0.0
	var planted := 0
	var stretch := 0.0
	var knee := 0
	var ball: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var was: Array[bool] = [false, false]
	var tilt := 0.0
	var low := 9.0
	var rest := -1.0
	for i in frames:
		if strip and i >= every * 17: break
		p.bot = {}
		match t:
			"shot": if i == 20 or i == 55: e.hurt(20, Vector3(.1, 0, -1).normalized(), e.middle(), "gun")
			"fall":
				if i == 15:
					var t0 := Time.get_ticks_usec()
					e.hurt(200, Vector3(.15, 0, -1).normalized(), e.middle(), "gun")
					print("building the fall took %.2f ms" % ((Time.get_ticks_usec() - t0) / 1000.0))
			"slash": p.bot.fan = i == 6
			"hang", "throw":
				if i == 10: p.bot.clasp = true
				if t == "hang" and i > 90: p.yaw = sin((i - 90) / 30.0) * .9
				if t == "throw" and i == 80: p.bot.clasp = true
		await get_tree().process_frame
		if not is_instance_valid(e): break
		var sk := e.sk
		var X := sk.global_transform
		for n: String in PARTS:
			if i < 4: continue
			if e.state == Clockman.S.DEAD:           # the simulated bones are not in the skeleton's own pose
				var b: PhysicalBone3D = e.bones[{"head": "head", "handL": "foreL", "handR": "foreR", "footL": "shinL", "footR": "shinR"}[n]]
				var k := e.smooth.bones.find(b)
				if k >= 0: pos[n].append(e.smooth.was[k].interpolate_with(e.smooth.now[k], Engine.get_physics_interpolation_fraction()) * Vector3(0, .2, 0))
			else: pos[n].append(X * sk.get_bone_global_pose(e.body.id[n]).origin)
		for j in 2:
			var s := "L" if j == 0 else "R"
			for q: Array in [["thigh", "shin"], ["shin", "foot"], ["arm", "fore"], ["fore", "hand"]]:
				var a: Vector3 = sk.get_bone_global_pose(e.body.id[q[0] + s]).origin
				var b: Vector3 = sk.get_bone_global_pose(e.body.id[q[1] + s]).origin
				stretch = maxf(stretch, absf(a.distance_to(b) - e.body.rest[q[0] + s].origin.distance_to(e.body.rest[q[1] + s].origin)))
			if e.state < Clockman.S.HELD:
				var foot: Transform3D = X * sk.get_bone_global_pose(e.body.id["foot" + s])
				var b: Vector3 = foot.origin + X.basis * (sk.get_bone_global_pose(e.body.id["foot" + s]).basis * e.body.rest["foot" + s].basis.inverse()) * Clockman.BALL
				var on: bool = e.swing[j] < 0
				if on and was[j]:
					var m := Vector2(b.x - ball[j].x, b.z - ball[j].z).length()
					slide = maxf(slide, m)
					slide_sum += m
					planted += 1
				ball[j] = b
				was[j] = on
				var hip := sk.get_bone_global_pose(e.body.id["thigh" + s]).origin
				var kn := sk.get_bone_global_pose(e.body.id["shin" + s]).origin
				var an := sk.get_bone_global_pose(e.body.id["foot" + s]).origin
				if (kn - hip.lerp(an, .5)).z > .01: knee += 1
		if e.state == Clockman.S.HELD: tilt = maxf(tilt, rad_to_deg(X.basis.y.angle_to(Vector3.UP)))
		if e.state == Clockman.S.DEAD:
			var v := 0.0
			for b: PhysicalBone3D in e.bones.values():
				v = maxf(v, b.linear_velocity.length())
				low = minf(low, b.global_position.y)
			if v < .15 and rest < 0: rest = e.st
			if v > .4: rest = -1
		if strip and i % every == 0 and (i >= 5): await _pic(t, i / every, e)
	var line := "LAB %-6s" % t
	for n: String in PARTS:
		var P: PackedVector3Array = pos[n]
		var step := 0.0
		var acc := 0.0
		var flick := 0
		var worst := 0
		var old := Vector3.ZERO
		for i in range(2, P.size()):
			step = maxf(step, P[i].distance_to(P[i - 1]))
			var a := P[i] - 2 * P[i - 1] + P[i - 2]
			if a.length() > acc:
				acc = a.length()
				worst = i
			if a.dot(old) < 0 and a.length() > .006 and old.length() > .006: flick += 1
			old = a
		line += " | %s step %.0f jolt %.0f@%d shiver %d" % [n, step * 1000, acc * 1000, worst, flick]
	line += " | foot slide max %.1f mm, mean %.2f mm" % [slide * 1000, slide_sum * 1000 / maxi(1, planted)] if planted else ""
	print(line + " | stretch %.0f mm, bad knees %d%s%s" % [stretch * 1000, knee, " | tilt %.0f" % tilt if tilt > 0 else "", " | lowest %.2f, at rest after %.1f s" % [low, rest] if low < 9 else ""])
	if p.holding: p.holding = null
	if e.alive(): g.men.erase(e)
	else: g.fallen.erase(e)
	e.queue_free()
	await get_tree().process_frame

## How long until a man who looks your way is suspicious, and until he is sure.
func _senses() -> void:
	for l in g.street.lamps: l.alive = false
	for c: Array in [["dark, standing", false, false], ["dark, crouched", false, true], ["under a lamp, standing", true, false], ["under a lamp, crouched", true, true]]:
		for dist: float in [4.0, 8.0, 14.0]:
			g.street.lamps[0].alive = c[1]
			p.global_position = Vector3(-2.5, .02, -7)
			p.velocity = Vector3.ZERO
			p.bot = {"crouch": c[2]}
			p.hp = 100
			for i in 30: await get_tree().process_frame
			var e := _man(Vector3(-2.5, 0, -7 - dist), PI)
			var t0 := g.time
			var a := -1.0
			var b := -1.0
			while g.time - t0 < 15 and b < 0:
				await get_tree().process_frame
				e.yaw = PI if e.state == Clockman.S.PATROL else e.yaw
				if a < 0 and e.state != Clockman.S.PATROL: a = g.time - t0
				if e.state >= Clockman.S.FIGHT: b = g.time - t0
			print("LAB senses, %s, %2d m, light %.2f: suspicious after %s, sure after %s" % [c[0], dist, p.light, "%.1f s" % a if a >= 0 else "never", "%.1f s" % b if b >= 0 else "never"])
			g.men.erase(e)
			e.queue_free()
			await get_tree().process_frame
	# seen, then gone into the dark: how soon do they lose you
	g.street.lamps[0].alive = false
	p.bot = {"crouch": true}
	var e := _man(Vector3(-2.5, 0, -20), PI)
	e.alert(false)
	for i in 20: await get_tree().process_frame
	e.last = Vector3(2.5, 0, -25)               # where he saw you last
	e.cool = 99
	var t0 := g.time
	while g.time - t0 < 15 and e.state != Clockman.S.SUSPECT:
		await get_tree().process_frame
	print("LAB senses, fighting, you crouch in the dark 13 m off: gives up after %.1f s" % (g.time - t0))

## A crate that is shot to pieces in the claw must leave the claw empty and both guns working.
func _crate() -> void:
	for kind: String in ["Crate", "Bottle"]:
		p.global_position = Vector3(0, .02, -2)
		var e := _man(Vector3(0, 0, -9), 0)
		var c := Prop.make(kind, Vector3(-.6, 1.5, -3.3), g)
		await _wait(5)
		p.holding = c
		c.take()
		await _wait(30)
		var had := p.holding == c
		c.shot(c.global_position, Vector3.BACK)
		await _wait(5)
		var empty := typeof(p.holding) == TYPE_NIL
		var ammo := p.ammo
		p.bot = {"shoot": true}
		await _wait(10)
		p.bot = {}
		e._fire()
		await _wait(5)
		print("LAB crate  | %s: held %s, claw empty after it broke %s, shots fired %d" % [kind, had, empty, ammo - p.ammo])
		g.men.erase(e)
		e.queue_free()
		await _wait(5)

func _press(k: int, on := true) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = k
	e.keycode = k
	e.pressed = on
	Input.parse_input_event(e)
	for i in 3: await get_tree().process_frame

func _button(b: int, on := true) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	e.pressed = on
	Input.parse_input_event(e)
	for i in 3: await get_tree().process_frame

func _stick(axis: int, v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	Input.parse_input_event(e)
	for i in 3: await get_tree().process_frame

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

## Sends made-up key and controller events through the real controls. The mouse pointer is never moved.
func _keys() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	g.auto = false
	await _wait(10)
	var a := p.global_position
	await _press(KEY_W)
	await _wait(60)
	print("LAB keys W for one second: %.2f m" % a.distance_to(p.global_position))
	await _press(KEY_SHIFT)
	a = p.global_position
	await _wait(60)
	print("LAB keys W + Shift: %.2f m" % a.distance_to(p.global_position))
	await _press(KEY_SHIFT, false)
	await _press(KEY_W, false)
	await _press(KEY_C)
	await _wait(30)
	print("LAB keys C: crouch %s, eyes at %.2f m" % [p.crouch, p.height])
	await _press(KEY_C, false)
	for k in [KEY_V, KEY_E]:
		await _press(k)
		await _press(k, false)
		print("LAB keys %s: slashing %s (%s)" % ["V" if k == KEY_V else "E", p.slash_t >= 0, p.cut])
		await _wait(60)
	await _press(KEY_E)
	await _wait(30)
	await _press(KEY_E, false)
	print("LAB keys E held half a second: %s" % p.cut)
	await _wait(60)
	p.ammo = 2
	await _press(KEY_R)
	print("LAB keys R: reloading %s" % (p.reload > 0))
	await _press(KEY_R, false)
	await _wait(80)
	await _stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	print("LAB pad R2: shots left %d of 6, pad %s" % [p.ammo, g.pad])
	await _stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	var y := p.yaw
	await _stick(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(30)
	await _stick(JOY_AXIS_RIGHT_X, 0.0)
	print("LAB pad right stick, half a second: turned %.0f degrees" % rad_to_deg(y - p.yaw))
	a = p.global_position
	await _stick(JOY_AXIS_LEFT_Y, -1.0)
	await _button(JOY_BUTTON_LEFT_STICK)
	await _button(JOY_BUTTON_LEFT_STICK, false)
	await _wait(60)
	print("LAB pad left stick + L3: %.2f m" % a.distance_to(p.global_position))
	await _stick(JOY_AXIS_LEFT_Y, 0.0)
	await _button(JOY_BUTTON_START)
	await _button(JOY_BUTTON_START, false)
	print("LAB pad Options: menu %s, paused %s" % [g.menu, get_tree().paused])
	await _press(KEY_DOWN)
	await _press(KEY_DOWN, false)
	await _press(KEY_DOWN)
	await _press(KEY_DOWN, false)
	await _press(KEY_RIGHT)
	await _press(KEY_RIGHT, false)
	print("LAB keys menu: line %d is '%s'" % [g.menu_i, g.menu_rows()[g.menu_i]])
	await _press(KEY_ESCAPE)
	await _press(KEY_ESCAPE, false)
	print("LAB keys Esc: menu %s, paused %s" % [g.menu, get_tree().paused])
	g.auto = true

## Pictures of every page of the HUD, in the window's own size.
func _hud() -> void:
	view = "eyes"
	g.hud.visible = true
	var e := _man(Vector3(1.5, 0, -8), PI)
	e.set_physics_process(false)
	e.seen = .55
	e.state = Clockman.S.SUSPECT
	g.auto = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	g.help_t = 5
	g.hud.word_t = 0
	g.whisper("five little suns. put them out.")
	for i in 40: await get_tree().process_frame
	p.hurt(20, Vector3(6, 0, -2))
	p.gloam = 60
	for i in 6: await get_tree().process_frame
	await _pic("hud", 0, e)
	g.menu = true
	g.menu_i = 2
	for i in 60: await get_tree().process_frame
	await _pic("hud", 1, e)
	g.pad = true
	await get_tree().process_frame
	await _pic("hud", 2, e)
	g.pad = false
	g.menu = false
	p.holding = e
	e.grab(p.cam.global_position + Vector3(-.78, .1, -2))
	for i in 40: await get_tree().process_frame
	await _pic("hud", 3, e)
	g.kills = 14
	g.time = 83
	g.drunk = 3
	g.broke = 2
	g.win()
	for i in 130: await get_tree().process_frame
	await _pic("hud", 4, e)

func _pic(t: String, n: int, e: Clockman) -> void:
	if view == "eyes": p.cam.current = true
	else:
		cam.current = true
		var c := e.middle()
		c.y = .95
		cam.look_at_from_position(c + Vector3(5.2, .5, 1.6), c)
	Auto.draw(g, true)
	await RenderingServer.frame_post_draw
	Auto.draw(g, false)
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/lab_%s_%02d.png" % [t, n]))
