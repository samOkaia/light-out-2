class_name LimbReview extends Node
## Every action of limbs, hands and gun through the player's own camera, at fixed moments:
##   shot.sh "--lab --limbs=idle,slash [--t=.1,.2,.3]" (pictures lr_<name>_<ms>.png)      auto.sh --lab --limbs=all --nopic (numbers only)
##   --plain: against a grey wall
## Everything runs on seconds, so --fixed-fps 45, 60 and 120 can be compared. Never touches the mouse.
const ALL := {"idle": [0., 4.5], "walk": [.6, 1.6], "run": [.8, 1.7], "turn": [.45, 1.35], "slash": [.0, .8], "slash2": [.0, 1.4], "grab": [0., .9], "hold": [1., 3.4], "throw": [0., .8], "thing": [0., 1.0], "drink": [0., 1.3], "shoot": [0., .45], "reload": [0., 1.25], "hurt": [0., .5], "miss": [0., .7], "land": [.3, 1.1]}
const PARTS := ["clasp", "fan", "gun", "view", "finger", "blade"]
var g: Game
var p: Player
var lab: Node
var at := PackedFloat32Array()
var pics := true

func _ready() -> void:
	process_priority = -10
	var todo: Array = ALL.keys()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--limbs=") and a != "--limbs=all": todo = Array(a.get_slice("=", 1).split(","))
		if a.begins_with("--t="):
			for v in a.get_slice("=", 1).split(","): at.append(float(v))
		if a == "--nopic": pics = false
	if pics: Auto.draw(g, false)
	g.hud.visible = false
	if OS.get_cmdline_user_args().has("--plain"):   # against a grey wall: only the movement counts
		var en := Environment.new()
		en.background_mode = Environment.BG_COLOR
		en.background_color = Color(.42, .45, .5)
		en.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		en.ambient_light_color = Color.WHITE
		p.cam.environment = en
		g.street.visible = false
		for n in g.get_children(): if n is MultiMeshInstance3D: n.visible = false
	await get_tree().process_frame
	await get_tree().physics_frame
	for t: String in todo: await _do(t)
	get_tree().quit()

func _do(t: String) -> void:
	seed(4)
	p.hp = 100
	p.ammo = 6
	p.gloam = 20
	p.velocity = Vector3.ZERO
	p.global_position = Vector3(0, .02, -8)
	p.reset_physics_interpolation()
	p.yaw = 0
	p.pitch = 0
	p.bot = {}
	p.slash_t = -1
	p.since = 9
	p.clasp_cd = 0
	p.reload = 0
	var e: Clockman
	var c: Prop
	var lamp: Lamp
	if t in ["grab", "hold", "throw"]: e = lab._man(Vector3(-.2, 0, -11.6), PI)
	if t in ["slash", "slash2"]: e = lab._man(Vector3(.2, 0, -10.3), PI)
	if t == "thing": p.pitch = -.47
	if t == "thing": c = Prop.make("Crate", Vector3(-.1, .3, -10.6), g)
	if t == "drink":
		for l in g.street.lamps:
			if l.alive and (lamp == null or l.global_position.distance_to(p.global_position) < lamp.global_position.distance_to(p.global_position)): lamp = l
		var h := lamp.head.global_position
		p.global_position = Vector3(h.x + (1.2 if h.x < 0 else -1.2), .02, h.z + 3.6)
		p.reset_physics_interpolation()
	var lead := 1.2 if not t in ["hold", "throw"] else 2.2     # let everything come to rest first
	var end: float = ALL[t][1]
	var when := at if not at.is_empty() else PackedFloat32Array()
	if when.is_empty():
		for i in 10: when.append(lerpf(ALL[t][0], end, i / 9.0))
	var shot := 0
	var now := -lead
	var done := {}
	var pos := {}
	for n: String in PARTS: pos[n] = PackedVector3Array()
	var trace := ""
	var next := 0.0
	var dt := 1.0 / 60
	while now < end:
		p.bot = {}
		var tap := func(key: String, k: String, s: float) -> void:
			if now >= s and not done.has(key):
				done[key] = true
				p.bot[k] = true
		if lamp:
			var v := lamp.head.global_position - p.cam.global_position
			p.yaw = atan2(-v.x, -v.z)
			p.pitch = asin(v.normalized().y) - .12
		match t:
			"walk": p.bot.move = Vector2(0, -1)
			"run":
				p.bot.move = Vector2(0, -1)
				p.bot.run = true
			"turn": p.yaw = -2.0 * smoothstep(.5, .85, now)
			"slash": tap.call("a", "fan", .05)
			"slash2":
				tap.call("a", "fan", .05)
				tap.call("b", "fan", .62)
			"grab", "thing", "drink": tap.call("a", "clasp", .05)
			"hold":
				tap.call("a", "clasp", -1.7)
				p.yaw = sin(maxf(0, now - .6) * 2.2) * .7
				if now > 0 and now < 2.4: p.bot.move = Vector2(0, -.7)
			"throw":
				tap.call("a", "clasp", -1.7)
				tap.call("b", "clasp", .05)
			"shoot": tap.call("a", "shoot", .03)
			"reload":
				tap.call("a", "shoot", -.6)
				tap.call("b", "reload", .05)
			"hurt":
				if now >= .03 and not done.has("a"):
					done.a = true
					p.hurt(20, p.global_position + Vector3(3, 0, -3))
			"miss":
				if not done.has("z"):
					done.z = true
					p.pitch = .3
				tap.call("a", "clasp", .05)
			"land": tap.call("a", "jump", -.2)
		if shot < when.size() and now + dt >= when[shot] - .001:
			if pics: await _pic(t, when[shot])
			shot += 1
		await get_tree().process_frame
		dt = get_process_delta_time()
		now += dt
		var I := p.cam.global_transform.affine_inverse()
		if now > -.1:
			pos.clasp.append(I * p.limbs.tip[0])
			pos.fan.append(I * p.limbs.tip[1])
			pos.gun.append(p.gun.position)
			pos.view.append(Vector3(p.cam.rotation.x, 0, p.cam.rotation.z))
			pos.finger.append(I * p.limbs.fingers[0][2].global_position - I * p.limbs.tip[0])
			pos.blade.append(I.basis * (p.limbs.blades[0].global_basis * Vector3.FORWARD))
		if now >= next and next < end:
			trace += " %.3f,%.3f,%.3f/%.3f" % [(I * p.limbs.tip[1]).x, (I * p.limbs.tip[0]).x, p.gun.position.y, p.cam.rotation.x]
			next += .2
	var line := "LAB limb %-7s" % t
	for n: String in PARTS:
		var P: PackedVector3Array = pos[n]
		var step := 0.0
		var acc := 0.0
		var flick := 0
		var old := Vector3.ZERO
		for i in range(2, P.size()):
			step = maxf(step, P[i].distance_to(P[i - 1]))
			var a := P[i] - 2 * P[i - 1] + P[i - 2]
			acc = maxf(acc, a.length())
			if a.dot(old) < 0 and a.length() > .004 and old.length() > .004: flick += 1
			old = a
		line += " | %s step %.0f jolt %.0f shiver %d" % [n, step * 1000, acc * 1000, flick]
	print(line)
	if OS.get_cmdline_user_args().has("--trace"): print("LAB trace %s:%s" % [t, trace])
	p.bot = {}
	if p.holding: p.holding = null
	p.reach = null
	p.drinking = null
	g.embers.clear()
	if is_instance_valid(e):
		g.men.erase(e)
		g.fallen.erase(e)
		e.queue_free()
	if is_instance_valid(c): c.queue_free()
	await get_tree().process_frame

func _pic(t: String, s: float) -> void:
	p.cam.current = true
	Auto.draw(g, true)
	await RenderingServer.frame_post_draw
	Auto.draw(g, false)
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/lr_%s_%04d.png" % [t, roundi(s * 1000)]))
