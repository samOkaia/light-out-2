class_name Lamp extends Node3D
## A Noonday street lamp. Can be shot out, or have its light drunk by the Clasp.
signal went_dark(lamp: Lamp, how: String)
const RADIUS := 7.6
var alive := true; var light := SpotLight3D.new(); var fill := OmniLight3D.new(); var model: Node3D; var glows: Array[MeshInstance3D] = []; var buzz := AudioStreamPlayer3D.new()
var head := Area3D.new()
func _ready() -> void:
	add_to_group("lamps")
	model = preload("res://assets/lamp.glb").instantiate(); add_child(model); Mats.apply(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer"); var n := ap.get_animation_list()[0]
	ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR; ap.play(n, -1, randf_range(.7, 1.0)); ap.seek(randf() * 4)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false): glows.append(m)
	light.position = Vector3(0, 3.92, 1.15); light.rotation.x = -PI / 2; light.light_color = Color("ffb060"); light.light_energy = 9.0
	light.spot_range = 9.5; light.spot_angle = 60; light.spot_attenuation = 0.8; light.shadow_enabled = true; light.shadow_bias = .04; add_child(light)
	fill.position = Vector3(0, 3.6, 1.15); fill.light_color = Color("ff9a48"); fill.light_energy = 1.3; fill.omni_range = 6.5; add_child(fill)
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); c.shape = CylinderShape3D.new(); c.shape.radius = .2; c.shape.height = 4.3; c.position.y = 2.15; b.add_child(c); add_child(b); b.add_to_group("solid")
	head.collision_layer = 16; head.collision_mask = 0; head.position = Vector3(0, 3.95, 1.15); var hc := CollisionShape3D.new(); hc.shape = SphereShape3D.new(); hc.shape.radius = .5; head.add_child(hc); add_child(head); head.set_meta("lamp", self)
	buzz.stream = preload("res://assets/snd/buzz.wav"); buzz.position = head.position; buzz.volume_db = -34; buzz.unit_size = 2; buzz.max_distance = 6; buzz.finished.connect(buzz.play); add_child(buzz); buzz.play(randf())
func ground_point() -> Vector3: return to_global(Vector3(0, 0, 1.15))
func go_dark(how: String) -> void:
	if not alive: return
	alive = false; buzz.stop(); went_dark.emit(self, how)
	var t := create_tween()
	if how == "drunk": t.tween_method(_level, 1.0, 0.0, .45)
	else:
		for v in [.1, 1.3, 0.0, .5, 0.0]: t.tween_callback(_level.bind(v)); t.tween_interval(.04)
func _level(v: float) -> void:
	light.light_energy = 9.0 * v; fill.light_energy = 1.3 * v; light.visible = v > .01; fill.visible = v > .01
	for g in glows: g.set_instance_shader_parameter("on", v)
