extends Node3D
## Strips of a street lamp being drunk, shot out or struck: xvfb-run godot --path game res://lamp_review.tscn --fixed-fps 60 -- --kind=drink|stop|shoot|smash [--t=0,.1,..] [--dist=3] [--len=1.15] [--crop=460] [--name=la_1] [--nopic]
var lamp: Lamp; var claw := Node3D.new(); var fingers: Array[Node3D] = []; var cam := Camera3D.new(); var s: Street
func arg(n: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--%s=" % n): return a.get_slice("=", 1)
	return d
func _box(p: Node3D, size: Vector3, at: Vector3) -> void:
	var m := MeshInstance3D.new(); m.mesh = BoxMesh.new(); m.mesh.size = size; m.position = at; m.material_override = Mats.get_mat("lacquer"); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; p.add_child(m)
func _claw() -> void:
	add_child(claw); _box(claw, Vector3(.16, .11, .16), Vector3(0, 0, .08)); _box(claw, Vector3(.09, .09, .8), Vector3(0, 0, .55))
	for i in 3:
		var r := Node3D.new(); claw.add_child(r); r.rotation.z = TAU * i / 3 + PI / 2; var f := Node3D.new(); r.add_child(f); f.position = Vector3(0, .07, 0); _box(f, Vector3(.045, .04, .26), Vector3(0, 0, -.13)); var g := Node3D.new(); f.add_child(g); g.position.z = -.26; _box(g, Vector3(.035, .03, .24), Vector3(0, 0, -.12)); fingers.append(f); fingers.append(g)
func _close(k: float) -> void:
	for i in 3: fingers[i * 2].rotation.x = lerpf(1.25, .85, k); fingers[i * 2 + 1].rotation.x = lerpf(-.2, -1.0, k)
func _ready() -> void:
	seed(3); process_priority = -5
	var fx := Fx.new(); add_child(fx); s = Street.new(); add_child(s); add_child(cam); cam.fov = 72; cam.current = true; _claw(); lamp = s.lamps[int(arg("lamp", "0"))]
	var kind := arg("kind", "drink"); var long := float(arg("len", "1.15")); var dist := float(arg("dist", "3")); var pic := not OS.get_cmdline_user_args().has("--nopic")
	var when := PackedFloat32Array(); for v in arg("t", "-.1,.05,.2,.4,.6,.8,1.0,1.17,1.3,1.8").split(","): when.append(float(v))
	var g := lamp.ground_point(); var side := -1.0 if g.x > 0 else 1.0; var ang := float(arg("ang", ".9"))
	cam.position = Vector3(g.x + side * dist * cos(ang), 1.6, g.z + dist * sin(ang)); var aim := lamp.head.global_position + Vector3(0, float(arg("up", "-.25")), 0); cam.look_at(aim); s.mirror.follow(cam)
	claw.visible = kind in ["drink", "stop"]; var from := cam.position + cam.global_basis * Vector3(-.6, .3, -.6); var sheet: Image; var crop := int(arg("crop", "460")); var now := -.35; var i := 0; var done := {}; var worst := 0.0; var last := lamp.part.Head.global_position as Vector3; var log := ""
	_draw(false); await get_tree().process_frame
	while i < when.size():
		await get_tree().process_frame
		var d := get_process_delta_time(); now += d; var k := now / long; var stop := .5 if kind == "stop" else 1.0
		if claw.visible:
			var p := lamp.grip(clampf(k, 0, 1), cam.position); if now < 0: p = from.lerp(p, smoothstep(-.35, 0, now))
			if k > stop: p = p.lerp(from, smoothstep(.0, .5, now - long * stop))
			claw.global_position = p; var to: Vector3 = lamp._middle() - p if k <= stop else -(cam.position - p) * Vector3(1, -1, 1); claw.basis = Basis.looking_at(to.normalized() + Vector3(.001, 0, 0) + (p - cam.position).normalized() * .5, Vector3.UP); _close(clampf(now / .06 + 1, 0, 1) if k <= stop + .02 else 0.0)
			if now >= 0 and not done.has("a"): done.a = 1; lamp.drink_start()
			if k > 0 and k < stop and lamp.alive: lamp.drink(k, claw.global_transform)
			if k >= stop and not done.has("b"):
				done.b = 1
				if kind == "stop": lamp.drink_stop()
				else: lamp.drink(1.0, claw.global_transform); lamp.go_dark("drunk")
		elif now >= 0 and not done.has("a"):
			done.a = 1; var dir := (lamp.head.global_position - cam.position).normalized()
			if kind == "smash": lamp.smash((dir + Vector3(0, 0, -.8)).normalized())
			else: lamp.hit(dir)
		if kind == "shoot" and now >= .45 and not done.has("b"): done.b = 1; lamp.hit((lamp.head.global_position - cam.position).normalized())
		if now + .5 * d >= when[i]:
			var hp: Vector3 = lamp.part.Head.global_position; log += " %.2f:(%.3f %.3f %.3f|%.2f %.2f)" % [now, hp.x, hp.y, hp.z, lamp.light.light_energy if lamp.light.visible else 0.0, lamp.heat]
			if pic:
				_draw(true); await RenderingServer.frame_post_draw; _draw(false); var im := get_viewport().get_texture().get_image(); var c := cam.unproject_position(aim) * float(im.get_width()) / get_viewport().get_visible_rect().size.x
				im = im.get_region(Rect2i(int(c.x) - crop / 2, int(c.y) - crop / 2, crop, crop)); im.convert(Image.FORMAT_RGB8); im.resize(384, 384, Image.INTERPOLATE_LANCZOS)
				if sheet == null: sheet = Image.create(384 * 5, 384 * ((when.size() + 4) / 5), false, Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, 384, 384), Vector2i(i % 5 * 384, i / 5 * 384))
			i += 1
	print("LAMP ", kind, log, " | busy ", lamp.busy, " running ", lamp.is_processing(), " fx ", LampFx.one.is_processing(), " alive ", lamp.alive, " state ", lamp.state)
	if sheet: sheet.save_png(ProjectSettings.globalize_path("res://../review/tmp/%s.png" % arg("name", "la_1")))
	get_tree().quit()
## Nothing is drawn between pictures: needs --fixed-fps.
func _draw(on: bool) -> void: RenderingServer.render_loop_enabled = on
