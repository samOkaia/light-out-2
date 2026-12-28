extends Node3D
## Pictures of blood and parting bodies: xvfb ... res://gore_review.tscn -- --lab "do=cut,crew,held,wall" [pre=go]
## Uses the real game with nobody in it; only the frames that are kept are drawn.
var g: Game
var cam := Camera3D.new()
var pre := "gr"
var only := []
var models := ["istra", "sorel", "neri", "venn", "tovan"]
func _ready() -> void:
	g = Game.new()
	add_child(g)
	for c in g.get_children():
		if c.get_script() and String(c.get_script().resource_path).ends_with("lab.gd"): c.queue_free()
	g.hud.visible = false
	add_child(cam)
	g.street.mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cam.fov = 40
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Auto.draw(g, false)
	seed(5)
	var todo := ["cut"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("do="): todo = Array(a.trim_prefix("do=").split(","))
		if a.begins_with("only="): only = Array(a.trim_prefix("only=").split(","))
		if a.begins_with("pre="): pre = a.trim_prefix("pre=")
	await _wait(10)
	for t: String in todo: await call("_" + t)
	get_tree().quit()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _man(model: String, at: Vector3, yaw: float) -> Clockman:
	while Clockman.CREW[(Clockman.born + 1) % Clockman.CREW.size()] != model: Clockman.born += 1
	var e := g.spawn([[at.x, at.z]])
	e.yaw = yaw
	e.yaw_was = yaw
	e.wait = 99
	e.dummy = true
	e.global_position = at
	e.base = at
	e.reset_physics_interpolation()
	e.settle()
	return e

func _shot(n: String, from: Vector3, to: Vector3, fov := 40.0) -> void:
	cam.fov = fov
	cam.look_at_from_position(from, to)
	cam.current = true
	g.player.cam.current = false
	g.street.mirror.follow(cam)
	Auto.draw(g, true)
	Engine.time_scale = .08
	for i in 2: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/%s_%s.png" % [pre, n]))
	Engine.time_scale = 1
	Auto.draw(g, false)

func _clean() -> void:
	for n in g.loose.get_children():
		if n is Clockman or n is Severed: n.queue_free()
	g.men.clear()
	g.fallen.clear()
	await _wait(2)

const HOW := ["head", "armL", "legR", "waist", "armR", "legL"]
## Each cut on a standing man, a moment after and once at rest.
func _cut() -> void:
	for i in HOW.size():
		if not only.is_empty() and not HOW[i] in only: continue
		var m: String = models[i % 5]
		var at := Vector3(-.6, 0, -8.6)
		var e := _man(m, at, PI + .35)
		await _wait(6)
		var t := Time.get_ticks_usec()
		var ok := Gore.cut(e, HOW[i], Vector3.UP, Vector3(.8 if HOW[i].ends_with("R") else -.8, .1, -.3))
		print(HOW[i], " ", m, " ", ok, "  %.2f ms" % ((Time.get_ticks_usec() - t) / 1000.0))
		await _wait(7)
		await _shot("%s_a" % HOW[i], at + Vector3(.3, 1.45, 2.3), at + Vector3(0, 1.0, 0), 50)
		await _wait(150)
		var c := e.middle()
		await _shot("%s_b" % HOW[i], c + Vector3(.5, 1.5, 1.9), c + Vector3(0, -.1, 0), 50)
		await _clean()

## The torn ends from close by, all models: the man is frozen the moment after.
func _crew() -> void:
	for m: String in models:
		for how: String in ["head", "armL", "legL", "waist"]:
			if not only.is_empty() and not (m in only and how in only): continue
			var at := Vector3(-.6, 0, -8.6)
			var e := _man(m, at, PI + .35)
			await _wait(4)
			Gore.cut(e, how, Vector3.UP, Vector3(-.8, .1, -.3))
			await _wait(4)
			var c := Gore.hole(e, how)
			var eye: Vector3 = {"head": Vector3(.25, .55, .6), "armL": Vector3(.75, .25, .55), "legL": Vector3(.6, -.45, .7), "waist": Vector3(.3, -.5, .9)}[how]
			await _shot("%s_%s" % [m, how], c + eye, c, 45)
			await _clean()

## In the claw: pulled until he parts.
func _held() -> void:
	for i in 4:
		var how: String = ["waist", "armR", "legL", "head"][i]
		if not only.is_empty() and not how in only: continue
		var at := Vector3(-.4, 0, -8.6)
		var e := _man(models[(i + 1) % 5], at, PI + .2)
		await _wait(3)
		e.grab(at + Vector3(0, 1.95, 0))
		await _wait(50)
		for k in 54:
			Gore.strain(e, k / 54.0, how, {"waist": Vector3(.35, -1, .1), "armR": Vector3(1, .1, .1), "legL": Vector3(-.7, -1, 0), "head": Vector3(.2, 1, 0)}[how])
			if k == 50: await _shot("held_%s_0" % how, at + Vector3(.2, 1.5, 2.2), at + Vector3(0, 1.15, 0), 50)
			await _wait(1)
		Gore.cut(e, how, Vector3.UP, {"waist": Vector3(.4, -.6, .1), "armR": Vector3(1, .1, .1), "legL": Vector3(-.7, -.4, 0), "head": Vector3(.3, .8, 0)}[how])
		await _wait(5)
		await _shot("held_%s_1" % how, at + Vector3(.2, 1.5, 2.2), at + Vector3(0, 1.0, 0), 50)
		await _wait(22)
		await _shot("held_%s_2" % how, at + Vector3(.3, 1.4, 2.4), at + Vector3(0, .8, 0), 50)
		await _clean()

## Bullets, a slash, a throw at the wall, blood on you.
func _wall() -> void:
	var at := Vector3(4.6, .14, -8.4)
	var e := _man("neri", at, PI * .5)
	await _wait(4)
	e.hurt(34, Vector3(1, .02, -.1).normalized(), e.middle() + Vector3(-.15, .1, 0), "gun")
	await _wait(6)
	await _shot("wall_gun", at + Vector3(-2.4, 1.5, 1.2), at + Vector3(0, 1.1, 0), 50)
	e.hurt(40, Vector3(.7, .1, -.7).normalized(), e.middle(), "slash")
	await _wait(6)
	await _shot("wall_slash", at + Vector3(-2.4, 1.5, 1.2), at + Vector3(0, 1.1, 0), 50)
	e.grab(e.global_position + Vector3(0, 1.9, 0))
	await _wait(10)
	e.release(Vector3(9, 2, -1))
	await _wait(28)
	await _shot("wall_throw", at + Vector3(-2.6, 1.5, 1.8), at + Vector3(.4, .9, 0), 55)
	await _wait(240)
	await _shot("wall_rest", at + Vector3(-2.4, 1.6, 1.8), at + Vector3(.2, .5, 0), 55)
	await _clean()

func _dbg() -> void:
	var at := Vector3(-.6, 0, -8.6)
	var e := _man("istra", at, PI + .35)
	await _wait(6)
	Gore.cut(e, "head", Vector3.UP, Vector3(-.8, .1, -.3))
	for i in 20:
		await _wait(6)
		print(e.middle(), " v ", e.bones.chest.linear_velocity, " p ", g.loose.get_children().filter(func(n: Node) -> bool: return n is Severed).map(func(n: Severed) -> Vector3: return n.middle()))

## Blood on a wall and on the car; then your own limbs and gun after close work, wet and washed.
func _marks() -> void:
	var w := Gore._see(Vector3(0, 1.3, -18.9), Vector3(-9, 1.3, -18.9))
	print("wall ", w.get("position"), w.get("collider"))
	Gore.hit(w.position + Vector3(.9, 0, 0), Vector3(-1, .05, .25), 3)
	Gore.hit(w.position + Vector3(.7, .1, -1.2), Vector3(-1, .0, 0), 2)
	var car := Gore._see(Vector3(0, .9, -7.0), Vector3(-6, .5, -7.0))
	print("car ", car.get("position"), car.get("collider"))
	Gore.hit(car.position + Vector3(.7, .2, 0), Vector3(-1, -.15, .1), 3)
	await _wait(60)
	await _shot("marks_wall", w.position + Vector3(2.6, .1, 1.4), w.position + Vector3(0, -.2, -.3), 55)
	await _shot("marks_car", car.position + Vector3(2.4, .7, 1.2), car.position, 50)

func _me() -> void:
	g.player.global_position = Vector3(0, .05, -5)
	var e := _man("venn", Vector3(.1, 0, -7.0), PI)
	await _wait(20)
	Gore.wet = Gore.WETTEST
	await _wait(5)
	var c := g.player.cam.global_transform
	e.hurt(200, Vector3(-.6, .1, -.7).normalized(), e.middle(), "slash")
	await _wait(7)
	g.limbs_seen() if g.has_method("limbs_seen") else null
	await _shot("me", c.origin, c.origin - c.basis.z, 72)

func _blue() -> void:
	var at := Vector3(-.6, 0, -8.6)
	var e := _man("istra", at, PI + .35)
	await _wait(6)
	Gore.cut(e, "head", Vector3.UP, Vector3(-.8, .1, -.3))
	await _wait(157)
	var c := e.middle()
	print(c, " cam ", c + Vector3(.5, 1.5, 1.9), g.player.global_position, " aabb ", e.meshes[0].custom_aabb)
	var kids := Gore.me.get_children()
	await _shot("blue0", c + Vector3(.5, 1.5, 1.9), c + Vector3(0, -.1, 0), 50)
	g.player.global_position = Vector3(0, 0, -30)
	await _wait(2)
	await _shot("blue1", c + Vector3(.5, 1.5, 1.9), c + Vector3(0, -.1, 0), 50)
	Gore.me.visible = false
	await _shot("blue2", c + Vector3(.5, 1.5, 1.9), c + Vector3(0, -.1, 0), 50)
	Gore.me.visible = true
	await _shot("blue3", c + Vector3(-.5, 1.5, 1.9), c + Vector3(0, -.1, 0), 50)

## Without pictures: twelve men lose something in every way, held, standing, fallen, thrown; does all of it come to rest?
func _twice() -> void:
	var at := Vector3(-.4, 0, -8.6)
	var e := _man("istra", at, PI + .2)
	e.grab(at + Vector3(0, 1.95, 0))
	await _wait(40)
	print(Gore.cut(e, "legL", Vector3.UP, Vector3(-.7, -.4, 0)))
	await _wait(60)
	print(Gore.cut(e, "legL", Vector3.UP, Vector3(-.5, -.6, 0)), " gone ", e.gone)
	await _wait(8)
	await _shot("twice0", at + Vector3(.2, 1.3, 2.2), at + Vector3(0, .9, 0), 55)
	await _wait(200)
	var c: Vector3 = Gore.me.pieces[-1].middle()
	await _shot("twice1", c + Vector3(.3, 1.3, 1.2), c, 55)

func _rest() -> void:
	var all: Array[Clockman] = []
	for r in 3:
		for i in HOW.size():
			var e := _man(models[(i + r) % 5], Vector3(-2.6 + i * 1.0, 0, -9.0 - r * 2.5), randf() * TAU)
			all.append(e)
	await _wait(5)
	for i in all.size():
		var e := all[i]
		var how: String = HOW[i % 6]
		if i % 3 == 0: e.grab(e.global_position + Vector3.UP * 1.9)
		elif i % 3 == 1: e.die(Vector3(randf_range(-3, 3), 1, 2), "test")
	await _wait(60)
	var done := 0
	var worst := 0.0
	for i in all.size():
		var t := Time.get_ticks_usec()
		done += int(Gore.cut(all[i], HOW[i % 6], Vector3.UP, Vector3(randf_range(-1, 1), .1, randf_range(-1, 1))))
		worst = maxf(worst, (Time.get_ticks_usec() - t) / 1000.0)
	await _wait(30)
	var twice := 0
	for i in all.size(): twice += int(Gore.cut(all[i], HOW[(i + 1) % 6], Vector3.UP, Vector3.RIGHT))
	for e in all:
		if e.state == Clockman.S.HELD: e.release(Vector3(4, 2, -3))
	await _wait(900)
	var still := all.filter(func(e: Clockman) -> bool: return e.lying).size()
	var bits := Gore.me.pieces.filter(func(p: Severed) -> bool: return is_instance_valid(p) and p.lying).size()
	var far := all.filter(func(e: Clockman) -> bool: return e.middle().distance_to(Vector3(0, 0, -12)) > 14 or e.middle().y < -.2).size()
	print("REST: %d men, cut %d + again %d, worst cut %.1f ms; lying still %d, alive %d, parts kept %d of which still %d, flown off %d" % [all.size(), done, twice, worst, still, g.men.size(), Gore.me.pieces.size(), bits, far])
	for e in all:
		if not e.lying: print("  not still: ", Clockman.S.keys()[e.state], " gone ", e.gone, " st ", e.st, " at ", e.middle(), " v ", e.bones.chest.linear_velocity if e.bones.has("chest") else null, " thrown ", e.thrown, " pooled ", e.pooled, " ember ", e.ember)

## What the worst moment costs to draw, against the same men untouched.
func _load() -> void:
	var all: Array[Clockman] = []
	for i in 5: all.append(_man(models[i], Vector3(-2.4 + i * 1.2, 0, -8.5), PI))
	await _wait(5)
	await _count("five men standing")
	for i in 5: Gore.cut(all[i], HOW[i], Vector3.UP, Vector3(randf_range(-1, 1), .1, .3))
	await _wait(8)
	await _count("five men cut in the same moment")
	await _wait(300)
	await _count("five seconds later")
	Gore.me.visible = false
	await _count("the same without blood and strands")

func _count(t: String) -> void:
	cam.look_at_from_position(Vector3(0, 1.6, -3.5), Vector3(0, 1, -8.5))
	cam.fov = 70
	cam.current = true
	Auto.draw(g, true)
	for i in 2: await RenderingServer.frame_post_draw
	printerr("%d ms  %s: %d draw calls, %d triangles" % [Time.get_ticks_msec(), t, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
	Auto.draw(g, false)

## The eight pictures for the report: only=1,2,..
func _go() -> void:
	g.street.mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var at := Vector3(-.4, 0, -8.6)
	for n in range(1, 9):
		if not only.is_empty() and not str(n) in only: continue
		if n == 1 or n == 2:
			var how := "waist" if n == 1 else "armR"
			var dir := Vector3(.5, -.7, .1) if n == 1 else Vector3(1, .1, .1)
			var e := _man("venn" if n == 1 else "istra", at, PI + .2)
			e.grab(at + Vector3(0, 1.95, 0))
			await _wait(50)
			for k in 54:
				Gore.strain(e, k / 54.0, how, dir)
				await _wait(1)
			if n == 2:
				await _shot("2", at + Vector3(.7, 2.0, 1.3), at + Vector3(.18, 1.85, 0), 50)
			else:
				Gore.cut(e, how, Vector3.UP, dir)
				await _wait(12)
				await _shot("1", at + Vector3(.2, 1.4, 2.1), at + Vector3(.1, 1.0, 0), 55)
		elif n == 3 or n == 4:
			var e := _man("istra" if n == 3 else "neri", at, PI + .3)
			await _wait(6)
			Gore.cut(e, "legL" if n == 3 else "waist", Vector3.UP, Vector3(-.8, .1, -.3))
			await _wait(420 if n == 3 else 200)
			var c := e.middle() if n == 3 else Gore.hole(e, "waist")
			await _shot(str(n), c + (Vector3(.6, 1.5, 1.9) if n == 3 else Vector3(.5, .85, 1.0)), c, 50)
		elif n == 5:
			var e := _man("sorel", at, PI + .15)
			await _wait(6)
			Gore.cut(e, "head", Vector3.UP, Vector3(-.5, .3, -.3))
			await _wait(9)
			await _shot("5", at + Vector3(.35, 2.05, 1.15), at + Vector3(0, 1.55, 0), 50)
		elif n == 6: await _me()
		elif n == 7: await _marks()
		elif n == 8:
			var e := _man("tovan", at, PI - .4)
			await _wait(6)
			Gore.cut(e, "armL", Vector3.UP, Vector3(.8, .1, .3))
			await _wait(32)
			var c := Gore.hole(e, "armL")
			await _shot("8", c + Vector3(.75, .25, .75), c + Vector3(-.05, -.05, 0), 45)
		await _clean()

func _time() -> void:
	for m: String in models:
		var s: PackedScene = load("res://assets/cast/%s.glb" % m)
		var n := s.instantiate()
		add_child(n)
		Mats.apply(n)
		var all: Array[MeshInstance3D] = []
		for i: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false): all.append(i)
		Lean.kept.erase(s.resource_path)
		var t := Time.get_ticks_msec()
		Lean.dress(n, s.resource_path, all)
		print("%s prepared in %d ms, %d surfaces to draw" % [m, Time.get_ticks_msec() - t, all.reduce(func(a: int, x: MeshInstance3D) -> int: return a + x.mesh.get_surface_count(), 0)])
		n.queue_free()
