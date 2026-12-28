extends Node
## Cuts and throws every kind, in the real street, with the real player's eye. Pictures pr_<name>.png, numbers PROP ...
##   xvfb-run -a -s "-screen 0 1600x1000x24" godot --path game --audio-driver Dummy --fixed-fps 60 --resolution 1280x720 res://prop_review.tscn -- --auto --props=row,again,throw,fixed,marks,glass,heap,take,fan,bag,count
##   with --headless: numbers only
var g: Game
var cam: Camera3D
var pics := true
var out := "res://../review/tmp/"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	pics = DisplayServer.get_name() != "headless"
	g = load("res://main.tscn").instantiate()
	add_child(g)
	await get_tree().process_frame
	g.auto = true
	for n in g.get_children():
		if n is Auto: n.queue_free()
	for e in g.men.duplicate():
		e.queue_free()
	g.men.clear()
	g.hud.visible = false
	g.rain.set_shader_parameter("eye", Vector3(0, 500, 0))
	g.player.set_process(false)
	g.player.set_physics_process(false)
	g.player.limbs.visible = false
	g.player.gun.visible = false
	cam = g.player.cam
	Auto.draw(g, false)
	var todo := ["count", "row", "again", "throw", "fixed", "glass", "heap", "take"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--props="): todo = Array(a.get_slice("=", 1).split(","))
	for i in 130: await get_tree().physics_frame
	for t: String in todo: await call("_" + t)
	Prop.cuts.sort(); Prop.works.sort()
	if Prop.cuts.size() > 0: print("PROP cuts %d: in the frame middle %.2f ms, worst %.2f; beside it middle %.1f ms, worst %.1f" % [Prop.cuts.size(), Prop.cuts[Prop.cuts.size() / 2] / 1000.0, Prop.cuts[-1] / 1000.0, Prop.works[Prop.works.size() / 2] / 1000.0, Prop.works[-1] / 1000.0])
	get_tree().quit()

func _wait(s: float) -> void:
	for i in int(s * 120): await get_tree().physics_frame

func _look(from: Vector3, at: Vector3, fov := 60.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, at)

func _pic(n: String) -> void:
	if not pics: return
	Auto.draw(g, true)
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path(out + "pr_%s.png" % n))
	print("PROP picture %s: %d draws, %d triangles" % [n, get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME), get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)])
	Auto.draw(g, false)

func _clear() -> void:
	for p: Prop in g.props.duplicate():
		if not p.freeze: p.queue_free()
	await _wait(.1)

func _new(k: String, at: Vector3, turn := 0.0) -> Prop:
	var p: Prop
	if Prop.STUFF.has(k):
		p = Prop.stand(k, Transform3D(Basis(Vector3.UP, turn), at), g, [])
		p.freeze = false
		p.rested = false
		p.collision_layer = 2
		p._own()
	else: p = Prop.make(k, at + Vector3.UP * Prop.KIND[k][2] * .5, g)
	return p

func _count() -> void:
	var still := 0
	var bars := 0
	for p in g.props: still += int(p.freeze); bars += int(p.bars)
	print("PROP loose things %d (frozen %d, in the way %d), awake %d, fixed things that answer %d, active bodies %d" % [g.props.size(), still, bars, g.props.filter(func(p: Prop) -> bool: return not p.freeze and not p.sleeping).size(), g.dress.fixed.size(), Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)])
	for v: Array in [["start", Vector3(0, 1.7, -1.2), Vector3(0, 1.4, -20)], ["alley", Vector3(-4.6, 1.7, -28.6), Vector3(-8, .4, -31.4)], ["mid", Vector3(1.5, 1.7, -19), Vector3(-5.6, .8, -25)]]:
		_look(v[1], v[2], 74)
		await _pic("c_" + v[0])

const KINDS := ["Barrel", "Trunk", "Chest", "Box", "CanA", "Drum", "Bag", "Tyre", "Bench", "Clock", "Commode", "Rocker", "Bucket", "Planter", "CaseA", "Ladder", "Truck", "Lid", "Crate", "Bin", "Barrier", "TinC", "Staves", "Lamp"]
const PLANES := [[Vector3(.1, 1, .1), Vector3(-1, 0, 0)], [Vector3(.75, .65, .1), Vector3(-.6, -.7, 0)], [Vector3(1, .1, .1), Vector3(0, -1, 0)]]
## every kind along three planes, six kinds a picture
func _row() -> void:
	for page in 4:
		await _clear()
		var all: Array[Prop] = []
		for i in 6:
			for z in 3:
				var p := _new(KINDS[page * 6 + i], Vector3(-3.1 + i * 1.22, .02, -7.2 + z * 1.75), .2 + z * .4)
				all.append(p)
		await _wait(.3)
		for i in all.size():
			Prop.blow_at = -99                    # the game itself cuts no more than five at once
			all[i].cut(all[i].global_position, PLANES[i % 3][0].normalized(), PLANES[i % 3][1])
		await _wait(.25)
		_look(Vector3(0, 3.1, -.1), Vector3(0, .3, -5.3), 58)
		await _pic("row%d_air" % page)
		await _wait(1.6)
		await _pic("row%d" % page)
	await _clear()

func _again() -> void:
	await _clear()
	for i in 4: _new(["Barrel", "Commode", "CanA", "Trunk"][i], Vector3(-2.2 + i * 1.5, .02, -5), .4)
	await _wait(.3)
	for k in 3:
		for p: Prop in g.props.duplicate():
			if not p.freeze and p.global_position.z < -3 and p.global_position.z > -7 and absf(p.global_position.x) < 3.4: p.cut(p.global_position, Vector3(randfn(0, 1), randfn(0, 1), randfn(0, .4)), Vector3(.3, 0, 0))
		await _wait(.5)
	await _wait(1)
	_look(Vector3(0, 1.8, -1.6), Vector3(0, .2, -5.2), 58)
	await _pic("again")
	print("PROP pieces after three rounds of cuts: %d" % Prop.scraps.size())
	await _clear()

## each kind against a wall and the ground
func _throw() -> void:
	await _clear()
	for i in KINDS.size():
		var p := _new(KINDS[i], Vector3(0, 1.2, -8.0))
		var m := p.mass
		p.take()
		await _wait(.05)
		p.let_go()
		p.hot = 1.6
		var dir := Vector3(1 if i % 2 == 0 else -1, .12, -.1).normalized()
		p.linear_velocity = dir * 17
		await _wait(.03)
		var v := p.linear_velocity.length()
		await _wait(.35)
		if i % 8 == 7:
			_look(Vector3(-1.5, 1.7, -2.5), Vector3(0, .8, -8), 74)
			await _pic("throw%d" % (i / 8))
		await _wait(1.0)
		var worst := 0.0
		for q in g.props:
			if not q.freeze: worst = maxf(worst, -q.global_position.y)
		print("PROP throw %-8s %5.1f kg: %4.1f m/s, pieces %d%s" % [KINDS[i], m, v, Prop.scraps.size(), "  UNDER THE GROUND" if worst > .3 else ""])
		if i % 8 == 7: await _clear()

func _slash_at(at: Vector3, n: Vector3, dir: Vector3) -> void:
	var t := Time.get_ticks_usec()
	var w := Dress.slash(at, n.normalized(), dir)
	print("PROP slash at %s: %s (%.2f ms)" % [at.snappedf(.1), w, (Time.get_ticks_usec() - t) / 1000.0])

func _fixed() -> void:
	await _clear()
	_look(Vector3(-1.4, 1.75, -18.6), Vector3(-4.8, 1.1, -20.8), 62)
	await _pic("stall0")
	_slash_at(Vector3(-4.1, 1.6, -20.8), Vector3(.1, 1, .35), Vector3(0, 0, -1))
	await _wait(.4)
	await _pic("stall1")
	await _wait(1.5)
	await _pic("stall2")
	_look(Vector3(1.6, 1.75, -9.3), Vector3(-2.2, .6, -12.0), 62)
	_slash_at(Vector3(-1.5, 1.0, -11.6), Vector3(.1, 1, .5), Vector3(0, 0, -1))
	for f in g.dress.fixed.duplicate():
		if f.kind == "Car": f.struck(Vector3(-1.6, .9, -12.9), Vector3(-9, 0, 0), 60)
	await _wait(.9)
	await _pic("car")
	_look(Vector3(2.0, 1.6, -11.6), Vector3(4.2, .8, -13.2), 62)
	_slash_at(Vector3(4.0, .7, -13.2), Vector3(.1, 1, .3), Vector3(1, 0, 0))
	await _wait(1.3)
	await _pic("hydrant")
	_look(Vector3(-2.0, 1.7, -2.0), Vector3(-5.4, 2.2, -4.6), 66)
	await _pic("awning0")
	_slash_at(Vector3(-5.0, 2.4, -4.6), Vector3(.2, .4, 1), Vector3(0, -1, 0))
	await _wait(.35)
	await _pic("awning1")
	await _wait(1.6)
	await _pic("awning2")
	_look(Vector3(2.4, 1.7, -15.8), Vector3(-1.7, .6, -17.6), 62)
	for p: Prop in g.props.duplicate():
		if p.kind == "Barrier" and p.global_position.z > -20: p.cut(p.global_position, Vector3(.8, .5, 0), Vector3(0, -1, 0))
	await _wait(1.2)
	await _pic("barrier")

func _marks() -> void:
	_look(Vector3(1.0, 1.6, -10.6), Vector3(-1.9, .7, -12.2), 50)
	await _pic("car0")
	_slash_at(Vector3(-1.5, 1.0, -11.6), Vector3(.1, 1, .5), Vector3(0, 0, -1))
	Dress.scar(Vector3(-.9, .02, -11.4), Vector3.UP, Vector3.RIGHT, 1.0, "stone")
	for f in g.dress.fixed.duplicate():
		if f.kind == "Car": f.struck(Vector3(-1.6, .8, -13.0), Vector3(-9, 0, 0), 60)
	for d in g.dress.scars: if d.visible: print("PROP scar ", d.global_position, d.size, d.texture_albedo)
	await _wait(1.2)
	await _pic("car1")
	_look(Vector3(2.4, 1.5, -11.9), Vector3(4.2, 1.0, -13.2), 62)
	_slash_at(Vector3(4.0, .7, -13.2), Vector3(.1, 1, .3), Vector3(1, 0, 0))
	Auto.draw(g, true)
	for i in 50: await RenderingServer.frame_post_draw
	await _pic("hydrant")

func _glass() -> void:
	_look(Vector3(-3.0, 1.7, -12.2), Vector3(-6, 1.7, -15.6), 66)
	_slash_at(Vector3(-5.8, 1.7, -15.4), Vector3(0, 1, .2), Vector3(0, 0, -1))
	var b := _new("Bucket", Vector3(-3.4, 1.7, -14.3))
	b.linear_velocity = Vector3(-15, 2, 0)
	b.hot = 1
	await _wait(.7)
	await _pic("glass1")

func _heap() -> void:
	_look(Vector3(-5.4, 1.8, -28.6), Vector3(-7.7, .4, -31.4), 66)
	var before := g.dress.bakes
	var e := g.spawn([[-6.6, -29.0]])
	await _wait(.3)
	e.grab(e.middle())
	await _wait(.1)
	e.release(Vector3(-5, 1.0, -10).normalized() * 12.5)
	await _wait(.4)
	await _pic("heap1")
	await _wait(2.5)
	await _pic("heap2")
	print("PROP path finder looked again %d times; blocks left %d" % [g.dress.bakes - before, g.dress.heaps.filter(func(h: Variant) -> bool: return h != null).size()])

## the real Fan against real things: furniture, a stall, the car, a window, a wall
func _fan() -> void:
	await _clear()
	var p := g.player
	p.set_process(true)
	p.set_physics_process(true)
	p.limbs.visible = true
	p.gun.visible = true
	for q: Array in [["Barrel", Vector3(-3.6, 0, -4.6), Vector3(-5.45, .8, -5.3)], ["Stall", Vector3(3.0, 0, -26.0), Vector3(4.7, 1.5, -26.0)], ["Car", Vector3(-.4, 0, -11.8), Vector3(-2.5, .9, -12.1)], ["Window", Vector3(4.6, .14, -15.0), Vector3(6, 1.7, -15.2)], ["Wall", Vector3(-5.0, .14, -29.7), Vector3(-6.9, 1.7, -32)], ["Heap", Vector3(-7.0, .14, -29.4), Vector3(-7.4, .5, -31.2)]]:
		p.global_position = q[1]
		p.reset_physics_interpolation()
		var v: Vector3 = q[2] - (q[1] + Vector3(0, 1.66, 0))
		p.yaw = atan2(-v.x, -v.z)
		p.pitch = atan2(v.y, Vector2(v.x, v.z).length())
		p.bot = {}
		await _wait(.6)
		var had := Prop.cuts.size()
		p.bot = {"fan": true}
		await get_tree().process_frame
		await get_tree().process_frame
		p.bot = {}
		await _wait(.45)
		await _wait(.8)
		print("PROP fan at %s: %d cuts, clangs %d, pieces %d" % [q[0], Prop.cuts.size() - had, p.did.clang, Prop.scraps.size()])
		await _pic("fan2_" + q[0])

## the real claw takes a barrel, a clock and a lamp from the wall
func _take() -> void:
	await _clear()
	var p := g.player
	p.set_process(true)
	p.set_physics_process(true)
	p.limbs.visible = true
	p.hp = 100
	for q: Array in [["Barrel", Vector3(-3.4, 0, -46.0), Vector3(-5.45, .6, -47.2)], ["Clock", Vector3(-3.0, 0, -22.9), Vector3(-5.66, 1.2, -22.85)], ["Trunk", Vector3(2.8, 0, -34.6), Vector3(5.55, .4, -35.75)], ["Lamp", Vector3(3.2, 0, -29.0), Vector3(6, 2.62, -29.35)], ["Bag", Vector3(2.9, 0, -51.3), Vector3(5.0, .4, -52.45)]]:
		p.global_position = q[1]
		p.reset_physics_interpolation()
		var v: Vector3 = q[2] - (q[1] + Vector3(0, 1.66, 0))
		p.yaw = atan2(-v.x, -v.z)
		p.pitch = atan2(v.y, Vector2(v.x, v.z).length())
		p.clasp_cd = 0
		p.bot = {}
		await _wait(.4)
		p.bot = {"clasp": true}
		await get_tree().process_frame
		await get_tree().process_frame
		p.bot = {}
		await _wait(1.0)
		var h: Variant = p.holding
		print("PROP claw: wanted %s, has %s" % [q[0], h.kind if h is Prop else str(h)])
		await _pic("take_" + q[0])
		p.pitch = 0
		p.yaw = 0
		await _wait(.3)
		p.bot = {"clasp": true}
		await get_tree().process_frame
		await get_tree().process_frame
		p.bot = {}
		await _wait(.6)
		await _pic("fly_" + q[0])
		await _wait(.5)

## cut faces from close by
func _close() -> void:
	await _clear()
	var k := ["Barrel", "Commode", "CanA", "Bag", "Box", "Bench", "Crate", "CaseA"]
	for i in 8: _new(k[i], Vector3(-1.9 + i % 4 * 1.25, .02, -5.6 + i / 4 * 1.7), .4)
	await _wait(.4)
	for p: Prop in g.props.duplicate():
		Prop.blow_at = -99
		if not p.freeze and absf(p.global_position.x) < 2.6 and p.global_position.z < -3 and p.global_position.z > -7 and p.mass > 2: p.cut(p.global_position, Vector3(.25, .9, .45), Vector3(.9, 0, .3))
	await _wait(1.8)
	for v: Array in [["a", Vector3(-1.4, 1.5, -2.2), Vector3(-1.0, .2, -4.9)], ["b", Vector3(1.4, 1.5, -2.2), Vector3(1.1, .2, -4.9)]]:
		_look(v[1], v[2], 56)
		await _pic("close_" + v[0])

func _bag() -> void:
	for k in ["Bag", "Bucket", "Bag", "CanA", "Bag", "Commode", "Bag", "Bin", "Crate", "Barrier"]:
		await _clear()
		var p := _new(k, Vector3(0, .02, -6))
		await _wait(.4)
		var a := Prop.cuts.size()
		p.cut(p.global_position, Vector3(.6, .7, .1), Vector3(-1, 0, 0))
		await _wait(.5)
		print("PROP one cut of %-8s: %d triangles, beside the game %.1f ms, in the frame %.2f ms" % [k, p.parts.reduce(func(n: int, q: Dictionary) -> int: return n + q.ix.size() / 3, 0) if is_instance_valid(p) else Prop.plans[k].reduce(func(n: int, q: Dictionary) -> int: return n + q.ix.size() / 3, 0), Prop.works[-1] / 1000.0, Prop.cuts[-1] / 1000.0 if Prop.cuts.size() > a else -1.0])

## what the furniture costs while nobody touches it
func _idle() -> void:
	var p := g.player
	p.set_process(true)
	p.set_physics_process(true)
	p.global_position = Vector3(-3.6, .14, -23.5)
	p.yaw = PI / 2
	await _wait(.5)
	var t := Time.get_ticks_usec()
	for i in 1000: g.dress._physics_process(.001)
	var a := Time.get_ticks_usec()
	for i in 1000: g.shove_props(p.global_position, .34, Vector3(1, 0, 0))
	var b := Time.get_ticks_usec()
	for i in 200: p._pick(6.0)
	var c := Time.get_ticks_usec()
	print("PROP at rest, microseconds: street %.1f per tick, walking past %.1f per tick, claw looks round %.0f, ten times a second" % [(a - t) / 1000.0, (b - a) / 1000.0, (c - b) / 200.0])
	t = Time.get_ticks_usec()
	for i in 5: g.dress._boxes()
	print("PROP path finder: list of boxes %.2f ms" % ((Time.get_ticks_usec() - t) / 5000.0))
	t = Time.get_ticks_usec()
	g.dress.paths(g.nav, false)
	a = Time.get_ticks_usec()
	while g.dress.baking: await get_tree().process_frame
	print("PROP path finder looks again: %.2f ms in the frame, done after %.0f ms" % [(a - t) / 1000.0, (Time.get_ticks_usec() - t) / 1000.0])
	for k in 3:
		var sum := [0.0, 0.0]
		for on in 2:
			for q: Prop in g.props:
				if q.freeze: q.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
			await _wait(.2)
			for i in 200:
				await get_tree().physics_frame
				sum[on] += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000
		print("PROP physics step without the frozen things %.3f ms, with them %.3f ms" % [sum[0] / 200, sum[1] / 200])

## a big thing thrown on the road, and one taken from the pavement: the men must know
func _nav() -> void:
	await _clear()
	var map := g.get_world_3d().navigation_map
	var far := func(a: Vector3, b: Vector3, p: Vector3) -> float:
		var best := 99.0
		var way := NavigationServer3D.map_get_path(map, a, b, true)
		for i in way.size() - 1: best = minf(best, Geometry3D.get_closest_point_to_segment(p, way[i] * Vector3(1, 0, 1), way[i + 1] * Vector3(1, 0, 1)).distance_to(p))
		return best
	var spot := Vector3(0, 0, -20)
	print("PROP way over the empty road passes the spot at %.2f m" % far.call(Vector3(0, 0, -17), Vector3(0, 0, -23), spot))
	var p := _new("Commode", spot + Vector3.UP * .5)
	await _wait(5)
	print("PROP with a commode lying there: %.2f m (at rest as a wall: %s, asleep %s)" % [far.call(Vector3(0, 0, -17), Vector3(0, 0, -23), spot), p.rested, p.sleeping])
	p.cut(p.global_position, Vector3(1, .3, 0), Vector3.RIGHT)
	await _wait(2)
	print("PROP after it was cut to pieces: %.2f m" % far.call(Vector3(0, 0, -17), Vector3(0, 0, -23), spot))
	var c: Prop
	for q in g.props:
		if q.kind == "Commode" and q.freeze: c = q
	var was := Vector3(-5.1, 0, -23.95)
	var a := NavigationServer3D.map_get_closest_point(map, was).distance_to(was)
	c.take()
	c.let_go()
	c.global_position = Vector3(0, 1, -30)
	await _wait(2)
	print("PROP the place of the commode by the wall: nearest walkable point %.2f m before, %.2f m after it was thrown away" % [a, NavigationServer3D.map_get_closest_point(map, was).distance_to(was)])


## the pictures for the report
func _best() -> void:
	_look(Vector3(2.4, 1.5, -11.9), Vector3(4.2, 1.0, -13.2), 62)
	_slash_at(Vector3(4.0, .7, -13.2), Vector3(.1, 1, .3), Vector3(1, 0, 0))
	Auto.draw(g, true)
	for i in 16:
		await RenderingServer.frame_post_draw
	await _pic("hydrant")
	await _take()
