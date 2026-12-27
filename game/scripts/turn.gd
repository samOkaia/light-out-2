extends Node3D
## Turntable for reviews: models side by side in the street's own light.
func _ready() -> void:
	var s := Street.new(); add_child(s); var c := Camera3D.new(); c.fov = 40; add_child(c); c.current = true
	var gear := preload("res://assets/gear.glb"); var man := preload("res://assets/clockman.glb")
	for i in 3:
		var m: Node3D = man.instantiate(); add_child(m); Mats.apply(m); m.position = Vector3(-1.4 + i * 1.3, 0, -9.2); m.rotation.y = [PI, PI * .72, 0.2][i]
	await _snap(c, Vector3(-.1, 1.35, -5.2), Vector3(-.1, 1.0, -9.2), "t_man")
	c.fov = 24; await _snap(c, Vector3(-1.2, 1.75, -7.2), Vector3(-1.35, 1.52, -9.2), "t_face")
	c.fov = 40
	var xs := {"Crate": -2.2, "Bin": -1.5, "Bollard": -1.0, "Stall": .7, "Cabinet": 2.6, "Barrier": -3.8, "Skip": 4.6}
	for n: String in xs: var g := Mats.pick(gear, n); add_child(g); g.position = Vector3(xs[n], {"Crate": .28, "Bin": .42}.get(n, 0.0), -12.5); if n != "Barrier": g.rotation.y = 0.25
	for m in get_children(): if m.find_child("Clockman", true, false): m.visible = false
	await _snap(c, Vector3(.3, 1.6, -6.2), Vector3(.3, .9, -12.5), "t_props")
	for m in ["Crate", "Bin", "Bollard", "Stall", "Cabinet", "Barrier", "Skip"]: get_node(m).visible = false
	var root := Node3D.new(); add_child(root); root.position = Vector3(0, 1.5, -8)
	for n in ["Gun", "HandR", "HandL"]: var g := Mats.pick(gear, n); root.add_child(g); g.position = Vector3(-.35, .1, 0); g.rotation.y = -PI / 2 - .3
	var d := Mats.pick(gear, "Drum"); root.add_child(d); d.position = Vector3(-.35, .1, 0) + Basis(Vector3.UP, -PI / 2 - .3) * Vector3(0, .012, -.045); d.rotation.y = -PI / 2 - .3
	for i in 9: var b := Mats.pick(gear, "Blade"); root.add_child(b); b.position = Vector3(.55, -.35, 0); b.rotation = Vector3(PI / 2, 0, 0); b.rotate_z((i - 4) * .2)
	for i in 3: var f := Mats.pick(gear, "Seg%d" % i); root.add_child(f); f.position = Vector3(-.8 + i * .65, .62, 0); f.rotation.y = -PI / 2
	for i in 3: var f := Mats.pick(gear, "Finger%d" % i); root.add_child(f); f.position = Vector3(-.7 + i * .22, -.35, 0); f.rotation.y = -PI / 2
	var p := Mats.pick(gear, "Palm"); root.add_child(p); p.position = Vector3(-.85, -.35, 0); p.rotation.y = -PI / 2
	await _snap(c, Vector3(0, 1.6, -5.6), Vector3(0, 1.62, -8), "t_gear")
	get_tree().quit()
func _snap(c: Camera3D, a: Vector3, b: Vector3, n: String) -> void:
	c.look_at_from_position(a, b); (get_child(0) as Street).mirror.follow(c)
	for i in 3: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/%s.png" % n))
