class_name Street extends Node3D
## Tinsel Row: model, ground, lamps, neon, sky. Lamps are the lights the player fights over.
var lamps: Array[Lamp] = []
var mirror := Mirror.new()
var env: Environment
const LAMPS := [[-4.0, -7.0, PI / 2], [4.0, -15.5, -PI / 2], [-4.0, -25.0, PI / 2], [4.0, -34.5, -PI / 2], [-4.0, -45.0, PI / 2]]
func _init() -> void:
	name = "Street"
func _ready() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_SKY; env.sky = Sky.new(); env.sky.sky_material = _sky(); env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("5f7fbe"); env.ambient_light_energy = 1.75
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true; env.fog_light_color = Color("1a2c54"); env.fog_density = 0.011; env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure = 1.25; env.tonemap_white = 5.0
	env.adjustment_enabled = true; env.adjustment_contrast = 1.16; env.adjustment_saturation = .92
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var moon := DirectionalLight3D.new(); moon.rotation = Vector3(-0.95, 0.55, 0); moon.light_color = Color("86a8ee"); moon.light_energy = 1.25
	moon.shadow_enabled = true; moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; moon.directional_shadow_max_distance = 60; add_child(moon)
	add_child(mirror)
	var s: Node3D = preload("res://assets/street.glb").instantiate(); add_child(s); Mats.apply(s)
	(s.find_child("Decals") as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground(Vector3(0, 0, -25), Vector2(7.24, 60), "sett", .66, "62656e")
	for x in [-4.87, 4.87]: _ground(Vector3(x, 0.14, -25), Vector2(2.5, 60), "slab", .50, "6e7078")
	_ground(Vector3(-12.6, 0.141, -30), Vector2(13.2, 4.0), "sett", .66, "585b64")
	_box(Vector3(0, -0.5, -25), Vector3(60, 1, 90)); 
	for x in [-5.0, 5.0]: _box(Vector3(x, 0.07, -25), Vector3(2.76, 0.14, 60))
	_box(Vector3(-12.6, 0.07, -30), Vector3(13.2, 0.14, 4))
	for b: Array in JSON.parse_string(FileAccess.get_file_as_string("res://assets/layout.json")): _box(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]))
	for l: Array in LAMPS:
		var lamp := Lamp.new(); add_child(lamp); lamp.position = Vector3(l[0], .14, l[1]); lamp.rotation.y = l[2]; lamps.append(lamp); _open_shade(lamp)
	_omni(Vector3(0, 3.0, -51.4), "ffb070", 3.0, 7.5); _omni(Vector3(-2.0, 9, -50.6), "ff4048", 3.4, 10.0)
	_omni(Vector3(4.6, 2.0, -12.5), "ffa058", 2.6, 5.5); _omni(Vector3(-4.6, 2.0, -14.0), "ffa860", 2.6, 5.5); _omni(Vector3(-17.8, 2.6, -29.4), "ffb060", 1.4, 5.5)
## The still copies that cast the lamp head's shadow need our one-sided materials: two-sided ones would shut the light in.
func _open_shade(lamp: Lamp) -> void:
	for mi: MeshInstance3D in lamp.find_children("*", "MeshInstance3D", true, false):
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			for i in mi.mesh.get_surface_count(): var src := mi.mesh.surface_get_material(i); mi.set_surface_override_material(i, Mats.get_mat(src.resource_name if src else "iron"))
func _sky() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/sky.gdshader"); m.set_shader_parameter("paint", Mats.PAINT); return m
func _omni(p: Vector3, c: String, e: float, r: float) -> OmniLight3D:
	var o := OmniLight3D.new(); o.position = p; o.light_color = Color(c); o.light_energy = e; o.omni_range = r; add_child(o); return o
func _box(p: Vector3, s: Vector3) -> void:
	var b := StaticBody3D.new(); b.position = p; var c := CollisionShape3D.new(); c.shape = BoxShape3D.new(); c.shape.size = s; b.add_child(c); add_child(b); b.add_to_group("solid")
func _ground(p: Vector3, s: Vector2, stone: String, water: float, tint: String) -> void:
	var g := MeshInstance3D.new(); g.mesh = PlaneMesh.new(); g.mesh.size = s; g.position = p; g.layers = 2; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/ground.gdshader"); m.set_shader_parameter("paint", Mats.PAINT); Mats.skin(m, stone)
	m.set_shader_parameter("mirror", mirror.get_texture()); m.set_shader_parameter("water", water); m.set_shader_parameter("tint", Color(tint)); m.set_shader_parameter("tile", Mats.SET[stone][0])
	g.material_override = m; add_child(g)
