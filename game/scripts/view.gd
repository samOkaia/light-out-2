extends Node3D
## Picture taker for reviews: --view name:x,y,z,yaw,pitch[;name:...]
func _ready() -> void:
	var s := Street.new(); add_child(s); s.add_child(Dress.new()); var c := Camera3D.new(); c.fov = 72; add_child(c); c.current = true; _man(Vector3(-1.7, 0, -23.4), -2.75); _man(Vector3(2.3, 0, -33), 2.6)
	for a in OS.get_cmdline_user_args():
		if not a.contains(":"): continue
		for v in a.split(";"):
			var n := v.get_slice(":", 0); var f := v.get_slice(":", 1).split_floats(",")
			c.position = Vector3(f[0], f[1], f[2]); c.rotation_degrees = Vector3(f[4], f[3], 0); s.mirror.follow(c)
			for i in 3: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/%s.png" % n))
	get_tree().quit()

## A Clockman standing with his carbine ready, posed by the game's own skeleton code.
func _man(p: Vector3, yaw: float) -> void:
	var m: Node3D = Clockman._next_model().instantiate(); add_child(m); Mats.apply(m); m.position = p; m.rotation.y = yaw
	var b := Body.new(); b.setup(m.find_children("*", "Skeleton3D", true, false)[0]); b.hip = Vector3(0, -.06, 0); b.chest_rot = Vector3(-.12, -.34, 0); b.head_rot = Vector3(-.04, -.05, -.06)
	b.hand_r = Vector3(.15, 1.30, -.20); b.gun_dir = Vector3(-.10, -.28, -1).normalized(); b.gun_top = Vector3(0, 1, -.2); b.foot = [Vector3(-.17, .10, -.10), Vector3(.17, .10, .16)]; b.apply()
