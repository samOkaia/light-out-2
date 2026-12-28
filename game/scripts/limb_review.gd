class_name LimbReview extends Node
## Every action of limbs, hands and gun through the player's own camera, at fixed moments:
##   shot.sh "--lab --limbs=idle,slash [--t=.1,.2,.3]" (pictures lr_<name>_<ms>.png)      auto.sh --lab --limbs=all --nopic (numbers only)
##   --plain: against a grey wall
## Everything runs on seconds, so --fixed-fps 45, 60 and 120 can be compared. Never touches the mouse.
const ALL := {"idle": [0., 4.5], "walk": [.6, 1.6], "run": [.8, 1.7], "turn": [.45, 1.35], "slash": [.0, .8], "slash2": [.0, 1.4], "grab": [0., .9], "hold": [1., 3.4], "throw": [0., .8], "thing": [0., 1.0], "drink": [0., 1.3], "shoot": [0., .45], "reload": [0., 1.25], "hurt": [0., .5], "miss": [0., .7], "land": [.3, 1.1],
	"left": [.05, .9], "right": [.05, .9], "up": [.05, .9], "over": [.05, .9], "low": [.05, .9], "slam": [.05, .9], "thrust": [.1, 1.0], "chain": [.05, 1.9], "far": [.0, 1.1],
	"tear": [.0, 1.3], "tear_u": [.0, 1.3], "tear_l": [.0, 1.3], "tear_r": [.0, 1.3], "tear_d": [.0, 1.3], "wall": [0., 4.], "wallslash": [.05, .9], "car": [0., 1.6], "carhold": [0., 2.4], "post": [.05, .8], "narrow": [0., 3.]}
const FLICKS := {"left": Vector2(9, 0), "right": Vector2(-9, 0), "up": Vector2(0, 8), "over": Vector2(0, -8), "tear_u": Vector2(0, 8), "tear_l": Vector2(9, 0), "tear_r": Vector2(-9, 0), "tear_d": Vector2(0, -8)}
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
	if OS.get_cmdline_user_args().has("--cost"):
		var a := Time.get_ticks_usec()
		for i in 500: p.limbs._process(.016)
		print("LAB cost of both limbs: %.3f ms a frame" % ((Time.get_ticks_usec() - a) / 500000.0))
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
	p.charge = -1
	p.tear = -1
	p.chain = 0
	p.throw_t = 0
	p.crouch = false
	p.limbs.fired = false
	p._place_cam()
	p.limbs.snap()
	p.since = 9
	p.clasp_cd = 0
	p.reload = 0
	var e: Clockman
	var c: Prop
	var lamp: Lamp
	if t in ["left", "right", "up", "over", "low", "slam", "chain"] and not OS.get_cmdline_user_args().has("--alone"): e = lab._man(Vector3(.1, 0, -10.2), PI)
	if t == "thrust": e = lab._man(Vector3(.1, 0, -11.0), PI)
	if t == "far": e = lab._man(Vector3(-.3, 0, -13.6), PI)
	if t.begins_with("tear"): e = lab._man(Vector3(-.2, 0, -10.6), PI)
	match t:
		"wall": _put(Vector3(5.2, .16, -16.4), -PI / 2 + .3)
		"wallslash": _put(Vector3(4.9, .16, -16.4), -PI / 2)
		"narrow": _put(Vector3(5.55, .16, -16.4), 0)
		"car": _put(Vector3(-1.0, .02, -10.2), PI / 2 - .9)
		"post": _put(Vector3(4.0, .16, -14.0), 0)
		"carhold":
			_put(Vector3(-.2, .02, -9.6), .75)
			e = lab._man(Vector3(-4.1, .14, -13.9), 0)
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
	var lead := 1.2 if not (t in ["hold", "throw"] or t.begins_with("tear")) else 2.2     # let everything come to rest first
	var end: float = ALL[t][1]
	var when := at if not at.is_empty() else PackedFloat32Array()
	if when.is_empty():
		for i in 12: when.append(lerpf(ALL[t][0], end, i / 11.0))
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
			"left", "right", "up", "over":
				if now >= .02 and now < .09: p.flick = FLICKS[t]
				tap.call("a", "fan", .05)
			"low":
				p.bot.crouch = true
				tap.call("a", "fan", .05)
			"slam":
				tap.call("j", "jump", -.25)
				tap.call("a", "fan", .05)
			"thrust": if now >= .05 and now < .45: p.bot.fan = true
			"chain":
				tap.call("a", "fan", .05)
				tap.call("b", "fan", .45)
				tap.call("c", "fan", .95)
			"far": tap.call("a", "clasp", .05)
			"tear", "tear_u", "tear_l", "tear_r", "tear_d":
				tap.call("a", "clasp", -1.7)
				if now >= -.03 and now < .1 and FLICKS.has(t): p.flick = FLICKS[t]
				tap.call("b", "fan", .02)
			"wall":
				if now > .5: p.yaw = -PI / 2 + .3 + (now - .5) * .9
				p.bot.move = Vector2(.3, 0) if now > 1.5 else Vector2.ZERO
			"wallslash", "post", "car": tap.call("a", "fan", .05)
			"narrow": p.bot.move = Vector2(.15, -.5)
			"carhold":
				tap.call("a", "clasp", .05)
				if now > 1.2: p.yaw = .75 + (now - 1.2) * .8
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
			_inside()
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
	print(line + " | inside solid: links %d tools %d of %d frames" % [bad_l, bad_t, bad_n])
	bad_l = 0
	bad_t = 0
	bad_n = 0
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

var bad_l := 0
var bad_t := 0
var bad_n := 0
var pq := PhysicsPointQueryParameters3D.new()
## Counts frames in which points along links and tools lie inside the solid world.
func _inside() -> void:
	bad_n += 1
	pq.collision_mask = 1
	var L := p.limbs
	var sp := p.get_world_3d().direct_space_state
	var l := false
	var o := false
	for s in 2:
		for i in 6:
			for q: Vector3 in [L.sho[s].lerp(L.elb[s], .4 + i * .12), L.elb[s].lerp(L.wri[s], i * .2)]:
				pq.position = q
				if not sp.intersect_point(pq, 1).is_empty():
					l = true
					if OS.get_cmdline_user_args().has("--where"): print("LAB inside: limb %d, point %d, %s, narrow %.2f tight %.2f shift %s hub %s" % [s, i, p.cam.global_transform.affine_inverse() * q, L.narrow[s], L.tight[s], L.shift[s], L.off[s]])
			pq.position = L.tip[s] + L.dirs[s] * (i * .2 * (.85 if s == 1 else .40))
			if not sp.intersect_point(pq, 1).is_empty(): o = true
	bad_l += int(l)
	bad_t += int(o)

func _put(at: Vector3, yaw: float) -> void:
	p.global_position = at
	p.reset_physics_interpolation()
	p.yaw = yaw

func _pic(t: String, s: float) -> void:
	p.cam.current = true
	Auto.draw(g, true)
	await RenderingServer.frame_post_draw
	Auto.draw(g, false)
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/mv_%s_%04d.png" % [t, roundi(s * 1000)]))
