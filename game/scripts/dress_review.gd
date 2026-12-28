extends Node3D
## Pictures of the dressed street: -- "name:x,y,z,yaw,pitch;..."  Prints triangles and draws with and without the dressing.
func _ready() -> void:
	var s := Street.new(); add_child(s)
	var d := Dress.new(); add_child(d)
	for f: Array in [["Stall", -4.75, -20.8, PI / 2], ["Stall", 4.7, -26.0, -PI / 2], ["Skip", -15.2, -28.9, 0.0], ["Cabinet", 5.45, -9.8, -PI / 2], ["Cabinet", -5.45, -39.0, PI / 2], ["Barrier", -1.7, -17.6, .25], ["Barrier", 1.9, -39.8, -.2],
		["Crate", 4.9, -5.2, .1], ["Crate", 5.2, -5.85, -.2], ["Bin", -5.2, -3.2, 0.0], ["Bin", 5.2, -21.8, 0.0], ["Bin", -9.5, -28.6, 0.0], ["Crate", -11.2, -31.4, 0.0], ["Crate", 5.1, -36.9, 0.0], ["Bin", 5.3, -46.5, 0.0]]:
		var g := Mats.pick(preload("res://assets/gear.glb"), f[0]); g.position = Vector3(f[1], (.14 if absf(f[1]) > 3.7 else 0.0) + (.28 if f[0] == "Crate" else .4 if f[0] == "Bin" else 0.0), f[2]); g.rotation.y = f[3]; add_child(g)
	var c := Camera3D.new(); c.fov = 72; add_child(c); c.current = true
	print("DRESS nodes %d, triangles in whole street incl. shells %d" % [d.nodes, d.tris])
	for a in OS.get_cmdline_user_args():
		if not a.contains(":"): continue
		for v in a.split(";"):
			var n := v.get_slice(":", 0); var f := v.get_slice(":", 1).split_floats(",")
			c.position = Vector3(f[0], f[1], f[2]); c.rotation_degrees = Vector3(f[4], f[3], 0); s.mirror.follow(c)
			var got := []
			for on in [false, true]:
				d.visible = on
				for i in 3: await RenderingServer.frame_post_draw
				got.append([RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME), get_viewport().get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)])
			print("DRESS %s: extra triangles in view %d (all passes %d), extra draws in view %d (all passes %d); street alone %d / %d" % [n, got[1][2] - got[0][2], got[1][0] - got[0][0], got[1][3] - got[0][3], got[1][1] - got[0][1], got[0][2], got[0][3]])
			get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/%s.png" % n))
	get_tree().quit()
