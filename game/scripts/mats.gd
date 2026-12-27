class_name Mats
## Turns the material names from Blender into the game's own materials.
const INK := preload("res://shaders/ink.gdshader")
const GLOW := preload("res://shaders/glow.gdshader")
const FLAT := preload("res://shaders/flat.gdshader")
const LINE := preload("res://shaders/outline.gdshader")
const PAINT := preload("res://assets/paint.png")
# surface: [picture set, metres per picture, relief, metal]
const SET := {"brick": [2.4, 1.0, 0.], "plaster": [2.4, 1.0, 0.], "stone": [1.6, 1.0, 0.], "wood": [1.6, 1.0, 0.], "metal": [1.2, 1.0, .75], "cloth": [.9, .8, 0.], "sett": [2.4, 1., 0.], "slab": [2.4, 1., 0.], "paintwork": [1.2, .6, 0.]}
# name: [set, tint, gloss, wet, grime, lift]
const P := {
	"iron": ["metal", "4a4f58", .05, .6, .6], "iron_dark": ["metal", "2c3036", .0, .6, .5], "metal": ["metal", "8a8e92", .0, .5, .5], "brass": ["metal", "a07a3c", .10, .3, .3], "amber_paint": ["paintwork", "c98420", .0, .4, .2],
	"brick_blue": ["brick", "66686e", .0, .45, .7], "brick_red": ["brick", "8a6458", .0, .45, .7], "brick_hotel": ["brick", "7a6a66", .0, .45, .7],
	"plaster": ["plaster", "7e8184", .0, .45, .8], "stone": ["stone", "8a8984", .0, .5, .7], "stone_dark": ["stone", "5e6064", .0, .5, .7], "kerb": ["stone", "74757a", .0, .9, .2],
	"slate": ["slab", "3a3f48", .1, .9, 0.], "trim": ["wood", "474a4c", .1, .4, .3], "door": ["wood", "4e3a34", .15, .4, .7], "shutter": ["metal", "666c70", .0, .5, .8],
	"curtain": ["cloth", "2a2622", 0., 0., 0.], "goods": ["cloth", "191a1e", 0., 0., 0.], "glass_dark": ["glass", "10151d", .3, .4, 0.], "sign_paint": ["paintwork", "c9c4b0", 0., .3, 0.], "sign_back": ["metal", "24262c", 0., .4, 0.],
	"shop_green": ["wood", "2f4a42", .1, .4, .9], "shop_red": ["wood", "5e2a2a", .1, .4, .9], "shop_blue": ["wood", "2e3f58", .1, .4, .9],
	"fascia_green": ["wood", "24382f", .15, .4, 0.], "fascia_red": ["wood", "4a2020", .15, .4, 0.], "fascia_blue": ["wood", "223048", .15, .4, 0.],
	"awning_a": ["cloth", "94908a", 0., .6, 0.], "awning_green": ["cloth", "35554a", 0., .6, 0.], "awning_red": ["cloth", "6e2e2e", 0., .6, 0.], "awning_blue": ["cloth", "354a68", 0., .6, 0.],
	"pot": ["stone", "7a5a48", 0., .3, 0.], "carpet": ["cloth", "5a1e26", 0., .5, 0.], "canopy": ["metal", "3a2024", .1, .4, 0.], "ink_flat": ["cloth", "07080c", 0., 0., 0.], "bulb_dead": ["glass", "3a4250", .3, .3, 0.],
	"foil": ["metal", "a8aeb8", .2, .3, 0.], "foil_b": ["metal", "6c7280", .2, .3, 0.], "sky_a": ["", "0f1626"], "sky_b": ["", "141d31"], "sky_c": ["", "1a253c"],
	"wood": ["wood", "8a7a68", 0., .5, .3], "wood_dark": ["wood", "4e443c", 0., .5, .3], "tarp": ["cloth", "3c4c5c", 0., .6, 0.], "tin": ["metal", "a2a6aa", .1, .3, 0.], "tin_red": ["metal", "8a3430", .1, .3, 0.], "tin_teal": ["metal", "3a625e", .1, .3, .3], "paper": ["cloth", "b0aa98", 0., .3, 0.], "rubber": ["cloth", "16171a", .2, .5, 0.],
	"lacquer": ["glass", "0c0f1e", .3, .3, 0.], "lacquer_edge": ["glass", "1c2a66", .3, .3, 0.], "blackglass": ["glass", "0a0e22", .35, .4, 0.],
	"steel": ["metal", "8c9096", .10, .3, 0.], "gunmetal": ["metal", "3a3e46", .12, .3, 0.], "ceramic": ["glass", "c4c8c8", .1, .3, 0.], "grip": ["wood", "5a3a28", .1, .2, 0.], "glove": ["cloth", "4a3e32", 0., .3, 0.], "sleeve": ["cloth", "2a2e36", 0., .3, 0.], "strap": ["cloth", "4a3626", .1, .2, 0.],
	"coat": ["cloth", "3a3b40", 0., .35, .15, .05], "coat_dark": ["cloth", "26272b", 0., .35, .15, .05], "hivis": ["cloth", "e0801c", 0., .1, .1, .30], "reflect": ["cloth", "d6d2c4", .2, 0., .1, .34], "helmet": ["paintwork", "cfc6ae", .15, .3, 0., .16], "boot": ["cloth", "17171a", .3, .5, 0., .03], "dial": ["glass", "f2e6cc", 0., 0., 0., 1.1], "slit": ["glass", "08080a", .3, 0., 0.], "emblem": ["metal", "c08a2c", .1, .2, 0., .12],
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
		m.set_shader_parameter("core", .5 if n in ["glow_lamp", "glow_bulb", "glow_warm", "glow_zenith"] else (.22 if n.contains("neon") else .0))
	else:
		if not P.has(n): push_error("No paint for material '%s'" % n)
		var p: Array = P.get(n, ["cloth", "ff00ff", 0., 0., 0.]); var set_name: String = p[0]
		if set_name == "": m.shader = FLAT; m.set_shader_parameter("base", Color(p[1])); cache[n] = m; return m
		m.shader = INK; m.set_shader_parameter("tint", Color(p[1])); m.set_shader_parameter("paint", PAINT)
		m.set_shader_parameter("gloss", p[2]); m.set_shader_parameter("wet", p[3]); m.set_shader_parameter("grime", p[4])
		if p.size() > 5: m.set_shader_parameter("lift", p[5])
		var q: Array = SET.get(set_name, [.8, .25, 0.]); m.set_shader_parameter("tile", q[0]); m.set_shader_parameter("slope", q[1]); m.set_shader_parameter("metal", q[2])
		if set_name == "glass": set_name = "clean"; m.set_shader_parameter("inking", .1); m.set_shader_parameter("tint", Color(p[1]) * 1.2)
		if set_name == "paintwork": set_name = "clean"
		skin(m, set_name)
	cache[n] = m
	return m
const G := {"glow_lamp": ["ffb860", 2.4], "glow_win": ["f09a4e", .95], "glow_winblue": ["5478c8", .6], "glow_shop": ["d88a4c", .75], "glow_door": ["ffb070", .9],
	"glow_warm": ["ffb060", 1.6], "glow_bulb": ["ffd090", 1.8], "glow_neonred": ["ff3560", 1.7], "glow_neoncyan": ["48e0ff", 1.5], "glow_hush": ["2f55ff", 1.6], "glow_ember": ["ff8a3a", 2.0], "glow_lens": ["ffc060", 2.0], "glow_zenith": ["fff0c8", 1.8]}

static func skin(m: ShaderMaterial, set_name: String) -> void:
	m.set_shader_parameter("tex_a", load("res://assets/tex/%s_a.png" % set_name)); m.set_shader_parameter("tex_n", load("res://assets/tex/%s_n.png" % set_name))

static func apply(root: Node, layer := 1) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, get_mat(src.resource_name if src else "iron"))
		mi.layers = layer
		if mi.name.contains("_line"): mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## One named object out of a model file, with its outline.
static func pick(scene: PackedScene, n: String, layer := 1) -> Node3D:
	var src := scene.instantiate(); var out := Node3D.new(); out.name = n
	for mi: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
		if mi.name == n or mi.name == n + "_line":
			mi.owner = null; mi.get_parent().remove_child(mi); mi.transform = Transform3D.IDENTITY; out.add_child(mi)
	src.free()
	if out.get_child_count() == 0: push_error("No object " + n)
	apply(out, layer); return out
