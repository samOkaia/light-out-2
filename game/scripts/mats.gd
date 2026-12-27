class_name Mats
## Turns the material names from Blender into the game's own materials.
const INK := preload("res://shaders/ink.gdshader")
const GLOW := preload("res://shaders/glow.gdshader")
const FLAT := preload("res://shaders/flat.gdshader")
const LINE := preload("res://shaders/outline.gdshader")
const PAINT := preload("res://assets/paint.png")
# name: [base, worn, wear, gloss, pattern]
const P := {
	"iron": ["35405c", "1f273d", .5, .45, 0], "iron_dark": ["222a42", "151b2e", .5, .4, 0], "metal": ["6d7a96", "48536e", .5, .4, 0],
	"brass": ["b08040", "6d4b2a", .4, .6, 0], "amber_paint": ["e09a2c", "a8641c", .4, .25, 0],
	"brick_blue": ["4a5880", "33406a", .6, .1, 1], "brick_red": ["74506a", "4d3a5c", .6, .1, 1], "brick_hotel": ["6a5a86", "46406c", .5, .1, 1],
	"plaster": ["66769a", "4a587e", .8, .08, 0], "stone": ["8b97b4", "5f6c8f", .6, .15, 0], "stone_dark": ["56638a", "3c486c", .6, .15, 0],
	"slate": ["2c3654", "1d2540", .5, .4, 2], "trim": ["2b3452", "1c2340", .3, .3, 0], "door": ["3a2f4c", "261f38", .5, .3, 3],
	"shutter": ["56628a", "343e60", .6, .35, 5], "curtain": ["20264a", "161b38", .3, 0., 0], "goods": ["151a34", "0f1328", .2, 0., 0],
	"glass_dark": ["131c3c", "223058", .8, .85, 0], "sign_paint": ["d5dcec", "9aa6c4", .5, .1, 0], "sign_back": ["1b1f3a", "12152b", .3, .4, 0],
	"shop_green": ["2f6266", "21464f", .5, .3, 0], "shop_red": ["7a3550", "55283f", .5, .3, 0], "shop_blue": ["33508c", "243a69", .5, .3, 0],
	"fascia_green": ["1f474d", "173539", .4, .3, 0], "fascia_red": ["5a2440", "401c31", .4, .3, 0], "fascia_blue": ["22386a", "192a50", .4, .3, 0],
	"awning_a": ["a9b4cf", "7f8bac", .4, .05, 0], "awning_green": ["2f6a6c", "214c52", .4, .05, 0], "awning_red": ["8c3a55", "652a42", .4, .05, 0], "awning_blue": ["34549a", "263d70", .4, .05, 0],
	"lacquer": ["1c2766", "10173e", .4, .85, 0], "lacquer_edge": ["3a50c8", "2436a0", .3, .8, 0], "blackglass": ["141c4c", "25337e", .6, .95, 0],
	"steel": ["7d8bab", "56637f", .5, .7, 0], "gunmetal": ["2f3a58", "1d2540", .5, .7, 0], "ceramic": ["c9d6ea", "93a3c4", .3, .8, 0], "grip": ["5b3a46", "3f2835", .5, .3, 3],
	"glove": ["33506e", "223750", .6, .15, 0], "sleeve": ["232c4a", "181f38", .6, .1, 0], "strap": ["6a4a4c", "4a3440", .5, .2, 0],
	"coat": ["2f3040", "1f2030", .6, .1, 0, .10], "coat_dark": ["20212e", "15161f", .5, .1, 0, .10], "hivis": ["ff9a1e", "e07c10", .3, .1, 0, .42], "reflect": ["f2ede0", "cfc8b8", .3, .3, 0, .46],
	"helmet": ["e8dcc4", "bfae90", .4, .45, 0, .30], "boot": ["1b1b26", "111119", .5, .35, 0, .08], "dial": ["fff3dc", "ffe4b8", .1, .2, 0, .75], "slit": ["0c0c14", "0c0c14", 0., .9, 0], "emblem": ["ffb030", "d88818", .3, .6, 0, .35],
	"pot": ["8a5a5e", "634050", .5, .1, 0], "carpet": ["7c2c48", "551f36", .3, 0., 0], "canopy": ["4a2440", "331a30", .3, .3, 0],
	"kerb": ["6b7796", "4a5676", .25, .3, 0], "ink_flat": ["0a0e1c", "0a0e1c", 0., 0., 0], "bulb_dead": ["5a6a94", "3a4668", .2, .8, 0],
	"foil": ["b8c6e6", "6f80ac", .7, .8, 0], "foil_b": ["7484b4", "46557f", .7, .8, 0],
	"sky_a": ["18224a", "18224a", 0., 0., 0], "sky_b": ["1f2c5a", "1f2c5a", 0., 0., 0], "sky_c": ["263568", "263568", 0., 0., 0],
	"wood": ["6b5a68", "473d52", .7, .1, 3], "wood_dark": ["453d56", "2e2940", .7, .1, 3], "tarp": ["41608c", "2d4569", .5, .1, 0], "tin": ["96a4c2", "6b7a9c", .4, .7, 0],
	"tin_red": ["9c3f52", "6b2c40", .4, .5, 0], "tin_teal": ["3b8688", "286064", .4, .5, 0], "paper": ["b9c2d6", "8d98b4", .4, 0., 0], "rubber": ["1c2136", "12162a", .4, .3, 0],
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
		var p: Array = P.get(n, ["ff00ff", "ff00ff", 0., 0., 0])
		m.shader = FLAT if n.begins_with("sky_") else INK
		m.set_shader_parameter("base", Color(p[0])); m.set_shader_parameter("base2", Color(p[1]))
		m.set_shader_parameter("wear", p[2]); m.set_shader_parameter("gloss", p[3])
		m.set_shader_parameter("pattern", p[4]); m.set_shader_parameter("paint", PAINT)
		if p.size() > 5: m.set_shader_parameter("lift", p[5])
	cache[n] = m
	return m
const G := {"glow_lamp": ["ffb860", 2.4], "glow_win": ["f09a4e", .95], "glow_winblue": ["5478c8", .6], "glow_shop": ["d88a4c", .75], "glow_door": ["ffb070", .9],
	"glow_warm": ["ffb060", 1.6], "glow_bulb": ["ffd090", 1.8], "glow_neonred": ["ff3560", 1.7], "glow_neoncyan": ["48e0ff", 1.5], "glow_hush": ["2f55ff", 1.6], "glow_ember": ["ff8a3a", 2.0], "glow_lens": ["ffc060", 2.0], "glow_zenith": ["fff0c8", 1.8]}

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
