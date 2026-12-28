extends Node3D
## Pictures of the eight kinds: xvfb ... res://foe_review.tscn -- --lab "do=row,back,far,one,near,cut,gear" [only=ticker,stoker] [pre=foe]
## Uses the real game with nobody in it, and every kind through its own class; only the frames that are kept are drawn.
const GEAR := ["Shield", "Pole", "GlazierLamp", "GlazierPack", "Charge", "Belt", "Key", "Blade", "BoilerDoor", "Pistol", "Cane", "Whistle", "ShoulderLamp", "Club"]
var g: Game
var cam := Camera3D.new()
var pre := "foe"
var only := []
var stood: Array[Node] = []                 # what belongs to the street and stays

func _ready() -> void:
	g = Game.new()
	add_child(g)
	for c in g.get_children():
		if c.get_script() and String(c.get_script().resource_path).ends_with("lab.gd"): c.queue_free()
	g.hud.visible = false
	add_child(cam)
	g.street.mirror.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Auto.draw(g, false)
	seed(5)
	var todo := ["row"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("do="): todo = Array(a.trim_prefix("do=").split(","))
		if a.begins_with("only="): only = Array(a.trim_prefix("only=").split(","))
		if a.begins_with("pre="): pre = a.trim_prefix("pre=")
	await _wait(10)
	stood = g.loose.get_children()
	for p in stood:      # nothing stands in the picture
		if p is Prop: p.visible = false
	for t: String in todo: await call("_" + t)
	get_tree().quit()

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _kinds() -> Array: return only if not only.is_empty() else Foes.ALL

func _man(kind: String, at: Vector3, yaw: float) -> Clockman:
	var e := g.spawn([[at.x, at.z]], false, kind)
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
		if not n in stood: n.queue_free()
	Gore.me.pieces.clear()
	g.men.clear()
	g.fallen.clear()
	await _wait(2)

func _line(z: float, yaw: float, step := .92) -> void:
	var k := _kinds()
	for i in k.size(): _man(k[i], Vector3((i - (k.size() - 1) * .5) * step, 0, z), yaw)
	await _wait(6)

## All of them side by side, from the front and from behind. Yaw PI looks at the camera.
func _row() -> void:
	await _line(-19.5, PI)
	await _shot("row", Vector3(0, 1.45, -12.9), Vector3(0, 1.0, -19.5), 38)
	await _clean()
func _back() -> void:
	await _line(-19.5, .25)
	await _shot("back", Vector3(0, 1.45, -12.9), Vector3(0, 1.0, -19.5), 38)
	await _clean()
## Twenty metres away, as the player sees them.
func _far() -> void:
	await _line(-28, PI + .2, .95)
	await _shot("far", Vector3(0, 1.65, -8), Vector3(0, 1.5, -28), 60)
	await _shot("farzoom", Vector3(0, 1.65, -8), Vector3(0, 1.1, -28), 22)
	await _clean()
func _one() -> void:
	for n: String in _kinds():
		_man(n, Vector3(-.75, 0, -8.6), PI + .3)
		_man(n, Vector3(.75, 0, -8.6), .5)
		await _wait(6)
		await _shot(n, Vector3(0, 1.45, -5.2), Vector3(0, 1.0, -8.6), 36)
		await _clean()
## The face and chest from an arm's length.
func _near() -> void:
	for n: String in _kinds():
		var e := _man(n, Vector3(-.5, 0, -8.6), PI + .25)
		await _wait(6)
		var h := e.head_pos()
		await _shot("near_" + n, h + Vector3(.1, .02, 1.45), h + Vector3(0, -.22, 0), 45)
		await _clean()
## One of each taken apart: the moment after, from two sides, and lying.
func _cut() -> void:
	for n: String in _kinds():
		for how: String in ["head", "armL", "legR", "waist"]:
			var at := Vector3(-.4, 0, -8.6)
			var e := _man(n, at, PI + .35)
			await _wait(4)
			var ok := Gore.cut(e, how, Vector3.UP, Vector3(.8 if how == "legR" else -.8, .1, -.3))
			print("%s %s %s" % [n, how, ok])
			await _wait(22 if how != "waist" else 16)
			await _shot("cut_%s_%s" % [n, how], at + Vector3(.3, 1.35, 2.5), at + Vector3(0, .95, 0), 50)
			await _clean()
## Hanging in the claw, and walking.
func _hang() -> void:
	for n: String in _kinds():
		var e := _man(n, Vector3(-.4, 0, -8.6), PI + .2)
		await _wait(3)
		e.grab(Vector3(-.4, 1.95, -8.6))
		await _wait(50)
		await _shot("hang_" + n, Vector3(-.2, 1.4, -6.0), Vector3(-.4, 1.1, -8.6), 50)
		await _clean()
func _gear() -> void:
	var i := 0
	for n: String in (GEAR if only.is_empty() else only):
		var p := Mats.pick(load("res://assets/foe_gear.glb"), n)
		add_child(p)
		var a := AABB()
		for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false): a = m.get_aabb() if a.size == Vector3.ZERO else a.merge(m.get_aabb())
		var s := a.size.length()
		p.position = Vector3(0, 1.5, -8.6) - a.get_center()
		var k: float = maxf(s * 1.25, .12)
		await _shot("gear_" + n, Vector3(0, 1.5, -8.6) + Vector3(-.75, .35, -.85).normalized() * k, Vector3(0, 1.5, -8.6), 45)
		await _shot("gearb_" + n, Vector3(0, 1.5, -8.6) + Vector3(.65, .3, .9).normalized() * k, Vector3(0, 1.5, -8.6), 45)
		p.free()
		i += 1
