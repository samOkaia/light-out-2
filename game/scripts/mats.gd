class_name Mats
## Turns the material names from Blender into the game's own materials.
const INK := preload("res://shaders/ink.gdshader")
const GLOW := preload("res://shaders/glow.gdshader")
const LINE := preload("res://shaders/outline.gdshader")
const PAINT := preload("res://assets/paint.png")
# name: [base, worn, wear, gloss, pattern]
const P := {
	"iron": ["35405c", "1f273d", .5, .45, 0], "iron_dark": ["222a42", "151b2e", .5, .4, 0],
	"brass": ["b08040", "6d4b2a", .4, .6, 0], "amber_paint": ["e09a2c", "a8641c", .4, .25, 0],
}
static var cache := {}

static func get_mat(n: String) -> Material:
	n = n.get_slice(".", 0)
	if cache.has(n): return cache[n]
	var m := ShaderMaterial.new()
	if n == "outline":
		m.shader = LINE
	elif n.begins_with("glow"):
		m.shader = GLOW
		var g: Array = G.get(n, ["ffc070", 2.2])
		m.set_shader_parameter("color", Color(g[0])); m.set_shader_parameter("power", g[1])
	else:
		if not P.has(n): push_error("No paint for material '%s'" % n)
		var p: Array = P.get(n, ["ff00ff", "ff00ff", 0., 0., 0])
		m.shader = INK
		m.set_shader_parameter("base", Color(p[0])); m.set_shader_parameter("base2", Color(p[1]))
		m.set_shader_parameter("wear", p[2]); m.set_shader_parameter("gloss", p[3])
		m.set_shader_parameter("pattern", p[4]); m.set_shader_parameter("paint", PAINT)
	cache[n] = m
	return m
const G := {"glow_lamp": ["ffb860", 2.4]}

static func apply(root: Node, layer := 1) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, get_mat(src.resource_name if src else "iron"))
		mi.layers = layer
		if mi.name.contains("_line"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
