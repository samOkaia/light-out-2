class_name Lamp extends Node3D
## A Noonday street lamp. Can be shot out, or have its light drunk by the Clasp.
signal went_dark(lamp: Lamp, how: String)
const RADIUS := 7.6
var alive := true; var whole := true; var light := SpotLight3D.new(); var fill := OmniLight3D.new(); var model: Node3D; var glows: Array[MeshInstance3D] = []
var head := Area3D.new()
var swing: MeshInstance3D                  # the lamp itself, moving
var still: MeshInstance3D                  # its shadow when far away
var look := randf() * .25

func _ready() -> void:
	add_to_group("lamps")
	model = preload("res://assets/lamp.glb").instantiate()
	add_child(model)
	Mats.apply(model)
	var ap: AnimationPlayer = model.find_child("AnimationPlayer")
	var n := ap.get_animation_list()[0]
	ap.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	ap.play(n, -1, randf_range(.7, 1.0))
	ap.seek(randf() * 4)
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		glows.append(m)
		if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		# the hanging head sways, and its cage throws moving bars on the street. Far away nobody sees that, but it would have
		# every lamp shadow drawn anew in every frame: there a still copy casts instead
		var s := MeshInstance3D.new()
		s.mesh = m.mesh
		for i in m.mesh.get_surface_count(): s.set_surface_override_material(i, m.get_surface_override_material(i))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		m.get_parent().add_child(s)
		s.global_transform = m.global_transform
		s.visible = false
		swing = m
		still = s
	light.position = Vector3(0, 3.92, 1.15)
	light.rotation.x = -PI / 2
	light.light_color = Color("ffb060")
	light.light_energy = 9.0
	light.spot_range = 9.5
	light.spot_angle = 60
	light.spot_attenuation = 0.8
	light.shadow_enabled = true
	light.shadow_bias = .04
	light.distance_fade_enabled = true        # the light itself never fades; its shadow does where it is a few pixels
	light.distance_fade_begin = 90
	light.distance_fade_shadow = 26
	light.distance_fade_length = 8
	add_child(light)
	fill.position = Vector3(0, 3.6, 1.15)
	fill.light_color = Color("ff9a48")
	fill.light_energy = 1.3
	fill.omni_range = 6.5
	add_child(fill)
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = CylinderShape3D.new()
	c.shape.radius = .2
	c.shape.height = 4.3
	c.position.y = 2.15
	b.add_child(c)
	add_child(b)
	b.add_to_group("solid")
	head.collision_layer = 16
	head.collision_mask = 0
	head.position = Vector3(0, 3.95, 1.15)
	var hc := CollisionShape3D.new()
	hc.shape = SphereShape3D.new()
	hc.shape.radius = .5
	head.add_child(hc)
	add_child(head)
	head.set_meta("lamp", self)

func _process(d: float) -> void:
	look -= d
	if look > 0 or still == null: return
	look = .25
	var c := get_viewport().get_camera_3d()
	if c == null: return
	var l := c.global_position.distance_to(head.global_position)
	if still.visible == (l > (15.0 if still.visible else 17.0)): return
	still.visible = not still.visible
	swing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if still.visible else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func ground_point() -> Vector3: return to_global(Vector3(0, 0, 1.15))

## First bullet cracks the glass, the second one kills the light.
func hit(dir: Vector3) -> void:
	if not alive: return
	if whole:
		whole = false
		Fx.play("glass", head.global_position, -6)
		Fx.burst(head.global_position, dir * .3 + Vector3.DOWN * .3, 8, Color("ffd890"), 3, .8, .8)
		var t := create_tween()
		for v in [.15, 1.2, .3, .9, .65]:
			t.tween_callback(_level.bind(v))
			t.tween_interval(.05)
	else: smash(dir)

func smash(dir: Vector3) -> void:
	if not alive: return
	Fx.play("glass", head.global_position, 2)
	Fx.burst(head.global_position, dir * .3 + Vector3.DOWN * .3, 26, Color("ffd890"), 4, 1.2, 1.0)
	go_dark("broken")

func drink_start() -> void: pass

## k runs from 0 to 1 while the claw swallows the light.
func drink(k: float, _claw: Transform3D) -> void:
	light.light_energy = 9.0 * (1 - k)

func drink_stop() -> void:
	if alive: light.light_energy = 9.0

func go_dark(how: String) -> void:
	if not alive: return
	alive = false
	went_dark.emit(self, how)
	var t := create_tween()
	if how == "drunk": t.tween_method(_level, 1.0, 0.0, .45)
	else:
		for v in [.1, 1.3, 0.0, .5, 0.0]:
			t.tween_callback(_level.bind(v))
			t.tween_interval(.04)

func _level(v: float) -> void:
	light.light_energy = 9.0 * v
	fill.light_energy = 1.3 * v
	light.visible = v > .01
	fill.visible = v > .01
	for g in glows: g.set_instance_shader_parameter("on", v)
