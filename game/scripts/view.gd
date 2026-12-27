extends Node3D
## Picture taker for reviews: --view name:x,y,z,yaw,pitch[;name:...]
func _ready() -> void:
	var s := Street.new(); add_child(s); var c := Camera3D.new(); c.fov = 72; add_child(c); c.current = true
	for a in OS.get_cmdline_user_args():
		if not a.contains(":"): continue
		for v in a.split(";"):
			var n := v.get_slice(":", 0); var f := v.get_slice(":", 1).split_floats(",")
			c.position = Vector3(f[0], f[1], f[2]); c.rotation_degrees = Vector3(f[4], f[3], 0); s.mirror.follow(c)
			for i in 3: await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/%s.png" % n))
	get_tree().quit()
