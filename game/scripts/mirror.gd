class_name Mirror extends SubViewport
## Draws the street upside down at half size; the wet ground shows it.
var cam := Camera3D.new()
var scale_down := 0.4
func _init() -> void:
	msaa_3d = Viewport.MSAA_DISABLED
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	positional_shadow_atlas_size = 0
	mesh_lod_threshold = 4.0
	add_child(cam)
	cam.cull_mask = 1 # not the ground (2), not hands and gun (4), not the ink contours (8)
func follow(c: Camera3D) -> void:
	var s := Vector2i(Vector2(c.get_viewport().get_visible_rect().size) * scale_down)
	var w := c.get_window()
	if w: s = Vector2i(Vector2(w.size) * scale_down)
	if size != s and s.x > 8 and s.y > 8: size = s
	cam.fov = c.fov; cam.near = c.near; cam.far = 60.0
	var t := c.global_transform
	var f := -t.basis.z
	t.origin.y = -t.origin.y
	f.y = -f.y
	cam.global_transform = Transform3D(Basis.IDENTITY, t.origin).looking_at(t.origin + f, Vector3.UP)
