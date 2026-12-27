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
	env.ambient_light_color = Color("6f8ae0"); env.ambient_light_energy = 0.62
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true; env.fog_light_color = Color("223468"); env.fog_density = 0.0075; env.fog_sky_affect = 0.0
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var moon := DirectionalLight3D.new(); moon.rotation = Vector3(-0.95, 0.55, 0); moon.light_color = Color("86a2ff"); moon.light_energy = 0.75
	moon.shadow_enabled = true; moon.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; moon.directional_shadow_max_distance = 60; add_child(moon)
	add_child(mirror)
	var s: Node3D = preload("res://assets/street.glb").instantiate(); add_child(s); Mats.apply(s)
	_ground(Vector3(0, 0, -25), Vector2(7.24, 60), Vector2(0.24, 0.15), 0.50, "39435f", "222b45")
	for x in [-4.87, 4.87]: _ground(Vector3(x, 0.14, -25), Vector2(2.5, 60), Vector2(0.9, 0.6), 0.60, "4c587a", "323c5a")
	_ground(Vector3(-12.6, 0.141, -30), Vector2(13.2, 4.0), Vector2(0.3, 0.2), 0.46, "39435f", "222b45")
	_box(Vector3(0, -0.5, -25), Vector3(60, 1, 90)); 
	for x in [-5.0, 5.0]: _box(Vector3(x, 0.07, -25), Vector3(2.76, 0.14, 60))
	_box(Vector3(-12.6, 0.07, -30), Vector3(13.2, 0.14, 4))
	for b: Array in JSON.parse_string(FileAccess.get_file_as_string("res://assets/layout.json")): _box(Vector3(b[0], b[1], b[2]), Vector3(b[3], b[4], b[5]))
	for l: Array in LAMPS:
		var lamp := Lamp.new(); add_child(lamp); lamp.position = Vector3(l[0], .14, l[1]); lamp.rotation.y = l[2]; lamps.append(lamp)
	_omni(Vector3(0, 3.0, -51.4), "ffb070", 3.0, 7.5); _omni(Vector3(-2.0, 9, -50.6), "ff3a66", 5.0, 11.0)
	_omni(Vector3(4.6, 2.0, -12.5), "ff9a5c", 1.6, 5.0); _omni(Vector3(-4.6, 2.0, -14.0), "ffa468", 1.6, 5.0); _omni(Vector3(-17.8, 2.6, -29.4), "ffb060", 1.4, 5.5)
func _sky() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/sky.gdshader"); m.set_shader_parameter("paint", Mats.PAINT); return m
func _omni(p: Vector3, c: String, e: float, r: float) -> OmniLight3D:
	var o := OmniLight3D.new(); o.position = p; o.light_color = Color(c); o.light_energy = e; o.omni_range = r; add_child(o); return o
func _box(p: Vector3, s: Vector3) -> void:
	var b := StaticBody3D.new(); b.position = p; var c := CollisionShape3D.new(); c.shape = BoxShape3D.new(); c.shape.size = s; b.add_child(c); add_child(b); b.add_to_group("solid")
func _ground(p: Vector3, s: Vector2, stone: Vector2, puddle: float, a: String, b: String) -> void:
	var g := MeshInstance3D.new(); g.mesh = PlaneMesh.new(); g.mesh.size = s; g.position = p; g.layers = 2; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new(); m.shader = preload("res://shaders/ground.gdshader"); m.set_shader_parameter("paint", Mats.PAINT)
	m.set_shader_parameter("mirror", mirror.get_texture()); m.set_shader_parameter("stone", stone); m.set_shader_parameter("puddle", puddle)
	m.set_shader_parameter("base", Color(a)); m.set_shader_parameter("base2", Color(b)); g.material_override = m; add_child(g)
