extends Node3D
## First proof: one object from Blender, lit, mirrored in a wet road, with sound. Walk with WASD and mouse.
var cam := Camera3D.new(); var mir := Mirror.new(); var yaw := 0.0; var pitch := 0.05
var label := Label.new(); var times: Array[float] = []
func _ready() -> void:
	var e := WorldEnvironment.new(); e.environment = Environment.new(); add_child(e)
	e.environment.background_mode = Environment.BG_COLOR; e.environment.background_color = Color("0c1430")
	e.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.environment.ambient_light_color = Color("5a78c8"); e.environment.ambient_light_energy = 0.55
	add_child(mir); add_child(cam); cam.position = Vector3(0, 1.65, 6); cam.fov = 70
	var g := MeshInstance3D.new(); g.mesh = PlaneMesh.new(); g.mesh.size = Vector2(60, 60); g.layers = 2; add_child(g)
	var gm := ShaderMaterial.new(); gm.shader = preload("res://shaders/ground.gdshader"); g.material_override = gm
	gm.set_shader_parameter("paint", Mats.PAINT); gm.set_shader_parameter("mirror", mir.get_texture())
	for x in [-3.0, 3.0]:
		var l: Node3D = preload("res://assets/lamp.glb").instantiate(); add_child(l); Mats.apply(l)
		l.position = Vector3(x, 0, -1 if x > 0 else 1)
		var ap: AnimationPlayer = l.find_child("AnimationPlayer"); var n := ap.get_animation_list()[0]
		ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR; ap.play(n)
		var o := SpotLight3D.new(); l.add_child(o); o.position = Vector3(0, 3.95, 1.15); o.rotation.x = -PI / 2
		o.light_color = Color("ffb35a"); o.light_energy = 9; o.spot_range = 9; o.spot_angle = 52; o.shadow_enabled = true
	var m := DirectionalLight3D.new(); m.rotation = Vector3(-.9, .7, 0); m.light_color = Color("7f9cff"); m.light_energy = .35; m.shadow_enabled = true; add_child(m)
	var a := AudioStreamPlayer.new(); a.stream = preload("res://assets/snd/buzz.wav"); a.volume_db = -14; add_child(a); a.finished.connect(a.play); a.play()
	var c := CanvasLayer.new(); c.add_child(label); add_child(c); label.position = Vector2(20, 14)
	var shot := OS.get_cmdline_user_args()
	if shot.has("--shot"): _shot()
	else: Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _shot() -> void:
	label.visible = false
	for i in 4: await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(ProjectSettings.globalize_path("res://../review/tmp/proof.png")); print("shot"); get_tree().quit()
func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= e.relative.x * .002; pitch = clampf(pitch - e.relative.y * .002, -1.4, 1.4)
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE: get_tree().quit()
func _process(d: float) -> void:
	cam.rotation = Vector3(pitch, yaw, 0)
	var v := Vector2(float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A)), float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W)))
	cam.position += Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y).normalized() * 3.5 * d
	mir.follow(cam)
	times.append(d); if times.size() > 90: times.pop_front()
	var s := 0.0; for t in times: s += t
	label.text = "%d frames per second   %d x %d   WASD, mouse, Esc quits" % [roundi(times.size() / s), get_window().size.x, get_window().size.y]
