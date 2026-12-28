class_name Mats
## Turns the material names from Blender into the game's own materials.
const INK := preload("res://shaders/ink.gdshader")
const GLOW := preload("res://shaders/glow.gdshader")
const WALL := preload("res://shaders/wall.gdshader")
const DECAL := preload("res://shaders/decal.gdshader")
const FLAT := preload("res://shaders/flat.gdshader")
const LINE := preload("res://shaders/outline.gdshader")
const PAINT := preload("res://assets/paint.png")
# surface: [picture set, metres per picture, relief, metal]
const SET := {"gun": [1., 1., .75], "limbs": [1., 1., 0.], "limb_steel": [1., 1., .6], "hands": [1., 1., 0.], "sleeves": [1., 1., 0.], "leather": [.25, 1., 0.], "wool": [.4, 1., 0.], "glaze": [.3, 1., 0.], "lacquer": [.5, 1., 0.], "timber": [.8, 1., 0.], "enamel": [.8, 1., 0.], "paintwood": [.8, 1., 0.], "zinc": [.8, 1., .6], "canvas": [.8, 1., 0.], "paper": [.3, 1., 0.], "blackglass": [.5, 1., 0.],
	"brick": [2.5, 1.0, 0.], "brick_b": [2.0, 1.0, 0.], "brick_c": [2.0, 1.0, 0.], "plaster": [3.6, 1.0, 0.], "panel": [2.5, 1.0, 0.], "shutter": [1.9, 1.0, .35], "stone": [1.5, 1.0, 0.], "wood": [1.6, 1.0, 0.], "metal": [1.0, 1.0, .75], "cloth": [.9, .8, 0.], "sett": [2.0, 1., 0.], "slab": [1.8, 1., 0.], "paintwork": [1.2, .6, 0.], "man_coat": [2.0, 1.0, 0.], "man_dial": [.14, .8, 0.], "man_rub": [.6, 1.0, 0.]}
# name: [set, tint, gloss, wet, grime, lift]
const P := {
	"iron": ["metal", "4a4f58", .05, .6, .6], "iron_dark": ["metal", "2c3036", .0, .6, .5], "metal": ["metal", "8a8e92", .0, .5, .5], "brass": ["metal", "a07a3c", .10, .3, .3], "amber_paint": ["paintwork", "c98420", .0, .4, .2],
	"brick_blue": ["brick_b", "8a8d9a", .0, .45, .8], "brick_red": ["brick", "c8a8a0", .0, .45, .8], "brick_hotel": ["brick_c", "9c8c90", .0, .45, .7],
	"plaster": ["plaster", "9a9ca4", .0, .45, .9], "stone": ["stone", "a09e9a", .0, .5, .6], "stone_dark": ["stone", "72747c", .0, .5, .6], "kerb": ["stone", "8a8b92", .0, .9, .2],
	"slate": ["slab", "3a3f48", .1, .9, 0.], "trim": ["panel", "585c60", -.2, .4, .3], "door": ["panel", "6a463a", -.1, .4, .7], "shutter": ["shutter", "8c969e", .30, .5, .8],
	"curtain": ["cloth", "2a2622", 0., 0., 0.], "goods": ["cloth", "191a1e", 0., 0., 0.], "glass_dark": ["glass", "10151d", .3, .4, 0.], "sign_paint": ["paintwork", "c9c4b0", 0., .3, 0.], "sign_gold": ["metal", "d8a04a", .12, .2, .1, .04], "sign_red": ["paintwork", "b8402e", .05, .2, .1, .03], "sign_teal": ["paintwork", "6ea8a0", .05, .2, .1, .03], "sign_back": ["metal", "24262c", 0., .4, 0.],
	"shop_green": ["wood", "2f4a42", .1, .4, .9], "shop_red": ["wood", "562a28", .1, .4, .9], "shop_blue": ["wood", "2e3f58", .1, .4, .9],
	"fascia_green": ["panel", "24443a", .0, .4, 0.], "fascia_red": ["panel", "5a2626", .0, .4, 0.], "fascia_blue": ["panel", "26344e", .0, .4, 0.],
	"awning_a": ["canvas", "a8a294", 0., .6, 0.], "awning_green": ["canvas", "35554a", 0., .6, 0.], "awning_red": ["canvas", "6e2e2e", 0., .6, 0.], "awning_blue": ["canvas", "354a68", 0., .6, 0.],
	"pot": ["stone", "7a5a48", 0., .3, 0.], "carpet": ["cloth", "5a1e26", 0., .5, 0.], "canopy": ["metal", "3a2024", .1, .4, 0.], "ink_flat": ["cloth", "07080c", 0., 0., 0.], "bulb_dead": ["glass", "3a4250", .3, .3, 0.],
	"foil": ["metal", "a8aeb8", .2, .3, 0.], "foil_b": ["metal", "6c7280", .2, .3, 0.], "sky_a": ["", "0f1626"], "sky_b": ["", "141d31"], "sky_c": ["", "1a253c"],
	"wood": ["wood", "8a7a68", 0., .5, .3], "wood_dark": ["timber", "5e5a58", 0., .5, .4, .03], "tarp": ["canvas", "3c4c5c", 0., .6, 0., .04], "tin": ["zinc", "b4b6b8", .1, .3, 0., .04], "tin_red": ["enamel", "96352c", .1, .3, 0., .06], "tin_teal": ["enamel", "3c6a64", .1, .3, .2, .05], "paper": ["cloth", "b0aa98", 0., .3, 0.], "rubber": ["leather", "1c1d22", .25, .5, 0., .06],
	"lacquer": ["glass", "0c0f1e", .3, .3, 0.], "lacquer_edge": ["glass", "1c2a66", .3, .3, 0.], "blackglass": ["glass", "0a0e22", .35, .4, 0.],
	"wood_new": ["timber", "a09a92", 0., .45, .3, .03], "label": ["paper", "c8c0ac", 0., .3, 0., .05], "wood_grey": ["timber", "8c8a84", 0., .5, .3, .03], "wood_edge": ["timber", "ccb898", 0., .35, .1, .04], "nail": ["zinc", "3c3634", .1, .3, 0.], "gear_rope": ["canvas", "8a7452", 0., .4, 0., .04], "stencil": ["canvas", "1a1a20", 0., .3, 0.], "stencil_w": ["canvas", "b8b8b0", 0., .3, .2, .06], "label_red": ["paper", "8a2a22", 0., .2, 0., .05],
	"zinc": ["zinc", "a4a8ac", .05, .45, .5, .04], "steel_dull": ["zinc", "62666c", .05, .4, .4, .03], "steel_edge": ["zinc", "a8aaac", .1, .3, .2, .04], "cast": ["enamel", "343a44", .15, .5, .4, .06], "cast_edge": ["enamel", "6c727c", .15, .4, .3, .06], "band": ["enamel", "b4b0a2", .1, .4, .3, .08], "skip_paint": ["enamel", "3a5c5c", .1, .5, .6, .05], "skip_edge": ["enamel", "7e9088", .1, .4, .4, .05], "lid": ["enamel", "444a54", .1, .6, 0., .08], "brass_hi": ["metal", "d0a860", .15, .2, .1, .05], "steel_hi": ["zinc", "c0c0bc", .1, .2, 0., .05], "hazard_wood": ["paintwood", "d08a24", .05, .3, .2, .16], "white_wood": ["paintwood", "c4c0b4", .05, .3, .2, .12],
	"cab_paint": ["enamel", "a8a28e", .1, .45, .6, .07], "cab_edge": ["enamel", "d2ccb8", .1, .4, .3, .08], "hazard": ["enamel", "c98422", .05, .3, .2, .16], "white_paint": ["enamel", "c4c0b2", .05, .3, .2, .14], "cab_sun": ["enamel", "cc9430", .2, .2, 0., .14], "crust": ["leather", "1a1614", .2, .2, 0.], "goo": ["leather", "3a2a1c", .5, .6, 0.], "cork": ["leather", "8a6844", 0., .2, 0.], "bottle": ["blackglass", "3c6450", .1, .3, 0., .10], "awning_b": ["canvas", "3e4c62", 0., .6, 0., .05], "sack": ["canvas", "8a7a60", 0., .5, .2, .03], "fish": ["lacquer", "a4aab0", .15, .5, 0., .05], "onion": ["leather", "9a6a42", .2, .3, 0., .04], "slateboard": ["lacquer", "3a3e46", 0., .3, 0., .03], "chalk": ["paper", "d8d8d0", 0., .2, 0., .10],
	"limb_black": ["limbs", "f0f0f0", .0, .25, 0., .34], "limb_steel": ["limb_steel", "f0f0f0", .0, .20, 0., .22], "limb_glass": ["limbs", "f0f0f0", .05, .15, 0., .22], "gun_metal": ["gun", "e6e6e6", .0, .2, 0., .10], "gun_hands": ["hands", "e6e6e6", .0, .3, 0., .10], "gun_sleeves": ["sleeves", "e6e6e6", .0, .3, 0., .10], "tape": ["canvas", "3a3630", .1, .3, 0., .08], "wire": ["cloth", "5a4a3a", .1, .3, 0., .06],
	"steel": ["metal", "8c9096", .10, .3, 0.], "gunmetal": ["metal", "3a3e46", .12, .3, 0.], "ceramic": ["glaze", "c8ccd0", .0, .2, 0., .05], "grip": ["timber", "7a5038", .15, .2, 0., .06], "glove": ["cloth", "4a3e32", 0., .3, 0.], "sleeve": ["cloth", "2a2e36", 0., .3, 0.], "strap": ["cloth", "4a3626", .1, .2, 0.],
	"coat": ["man_coat", "4a4b52", 0., .30, .10, .05], "coat_yoke": ["man_coat", "393a41", -.12, .20, .10, .04], "coat_dark": ["cloth", "26272b", 0., .35, .15, .05], "trousers": ["man_coat", "34363e", 0., .35, .10, .04], "coat_plain": ["man_coat", "4a4b52", 0., .30, .10, .05], "coat_in": ["cloth", "1c1c20", 0., .1, 0., .02], "coat_edge": ["cloth", "3a3a40", 0., .3, .1, .04],
	"hivis": ["man_coat", "e07a12", 0., .1, .1, 1.6], "reflect": ["man_coat", "d2cebf", .1, 0., .1, 1.0], "hivis_b": ["cloth", "e07a12", 0., .1, .1, 1.6], "reflect_b": ["cloth", "cac6b8", .1, 0., .1, 1.0], "sun": ["cloth", "cf7a1a", .1, .1, .1, .6], "patch": ["cloth", "202126", 0., .2, 0., .03],
	"helmet": ["paintwork", "b9b09a", .1, .3, 0., .22], "emblem": ["metal", "c08a2c", .1, .2, 0., .10], "dial": ["man_dial", "dcd2bc", 0., 0., 0., 1.6], "slit": ["glass", "08080a", .3, 0., 0.], "bezel": ["metal", "8a7a5c", .10, .3, .2, .03],
	"mask": ["man_rub", "26262a", .05, .3, 0., .03], "casing": ["man_rub", "24252a", .10, .3, .1, .03], "leather": ["man_rub", "40322a", .10, .3, .1, .04], "strap_man": ["man_rub", "3a302a", .05, .3, .1, .03], "glove_man": ["man_rub", "50483e", .05, .3, .1, .04], "boot": ["man_rub", "3c3630", .15, .4, .1, .05], "sole": ["man_rub", "141416", .0, .4, .4, .01], "lace": ["cloth", "6a5e4a", 0., .2, .2, .03], "rope": ["cloth", "8a7c62", 0., .2, .1, .04],
	"foe_amber": ["enamel", "cf8420", .05, .3, .25, .55], "foe_amber_e": ["enamel", "6a5a44", .1, .3, .2, .10], "foe_white": ["enamel", "bcb6a4", .05, .35, .3, .30], "foe_white_e": ["enamel", "6c6a64", .1, .3, .2, .08], "foe_black": ["enamel", "545a64", .12, .4, .4, .16], "canvas_pad": ["canvas", "4a4438", 0., .4, .2, .05],
	"foe_fire": ["enamel", "ff7a1c", 0., 0., 0., 4.0], "foe_eye": ["glass", "ff9c2c", 0., 0., 0., 2.6], "foe_port": ["glass", "ffc67c", 0., 0., 0., 1.7], "foe_brass": ["metal", "c89a4c", .12, .2, .2, .12], "foe_iron": ["enamel", "3a3f48", .10, .4, .3, .12],
	"buckle": ["metal", "8e8a80", .10, .3, .1, .02], "steel_toe": ["metal", "74767a", .10, .3, .2, .02], "gunmetal_man": ["metal", "3e424a", .15, .3, 0., .03], "gunwood": ["wood", "54402f", .15, .3, 0., .02],
}
## The houses: damp, soot and water runs. Only street.glb uses these names (green vertex colour = soot).
const HOUSE := ["brick_blue", "brick_red", "brick_hotel", "plaster", "stone", "stone_dark", "kerb", "shop_green", "shop_red", "shop_blue", "fascia_green", "fascia_red", "fascia_blue", "shutter"]
static var cache := {}

static func get_mat(n: String) -> Material:
	n = n.get_slice(".", 0)
	if cache.has(n): return cache[n]
	var m := ShaderMaterial.new()
	if n.begins_with("outline"):
		m.shader = LINE
		if n == "outline_cast": m.set_shader_parameter("back", .035)
	elif n == "decal": m.shader = DECAL; m.set_shader_parameter("tex_a", load("res://assets/tex/decals_a.png"))
	elif n.begins_with("glow"):
		m.shader = GLOW
		var g: Array = G.get(n, ["ffc070", 2.2])
		m.set_shader_parameter("color", Color(g[0])); m.set_shader_parameter("power", g[1])
		if n in ["glow_win", "glow_pane", "glow_dusk", "glow_shop", "glow_winblue", "glow_door"]: m.set_shader_parameter("room", 1.0)
		if n in ["glow_shop", "glow_dusk"]: m.set_shader_parameter("shelves", 1.0)
		m.set_shader_parameter("core", .5 if n in ["glow_lamp", "glow_bulb", "glow_warm", "glow_zenith", "glow_flood", "glow_fuse", "glow_amber"] else (.22 if n.contains("neon") else .0))
	elif n.begins_with("crew_"):
		# a whole person from the character database: his own pictures, our light and ink
		m.shader = INK; m.set_shader_parameter("paint", PAINT); m.set_shader_parameter("tint", Color(.66, .67, .72)); m.set_shader_parameter("tile", 1.0); m.set_shader_parameter("slope", 1.0)
		m.set_shader_parameter("wet", .30); m.set_shader_parameter("grime", .10); m.set_shader_parameter("lift", 3.6); m.set_shader_parameter("masked", 1.0); m.set_shader_parameter("metal", .10)
		var f := "res://assets/cast/%s_%%s.png" % n.trim_prefix("crew_"); m.set_shader_parameter("tex_a", load(f % "a")); m.set_shader_parameter("tex_n", load(f % "n"))
	elif n.begins_with("real_"):
		# a scanned prop with pictures of its own (assets/real/<name>_a.png colour + ink, _n.png slope, roughness, metal)
		m.shader = INK; m.set_shader_parameter("paint", PAINT); m.set_shader_parameter("tint", Color(.62, .62, .66)); m.set_shader_parameter("tile", 1.0); m.set_shader_parameter("slope", 1.0)
		m.set_shader_parameter("wet", .45); m.set_shader_parameter("grime", .25)
		var f := "res://assets/real/%s_%%s.png" % n.trim_prefix("real_"); m.set_shader_parameter("tex_a", load(f % "a")); m.set_shader_parameter("tex_n", load(f % "n"))
	else:
		if not P.has(n): push_error("No paint for material '%s'" % n)
		var p: Array = P.get(n, ["cloth", "ff00ff", 0., 0., 0.]); var set_name: String = p[0]
		if set_name == "": m.shader = FLAT; m.set_shader_parameter("base", Color(p[1])); cache[n] = m; return m
		m.shader = WALL if n in HOUSE else INK; m.set_shader_parameter("tint", Color(p[1])); m.set_shader_parameter("paint", PAINT)
		m.set_shader_parameter("gloss", p[2]); m.set_shader_parameter("wet", p[3]); m.set_shader_parameter("grime", p[4])
		if p.size() > 5: m.set_shader_parameter("lift", p[5])
		var q: Array = SET.get(set_name, [.8, .25, 0.]); m.set_shader_parameter("tile", q[0]); m.set_shader_parameter("slope", q[1]); m.set_shader_parameter("metal", q[2])
		if set_name == "glass": set_name = "clean"; m.set_shader_parameter("inking", .1); m.set_shader_parameter("tint", Color(p[1]) * 1.2)
		if set_name == "paintwork": set_name = "clean"
		if set_name == "limb_steel": set_name = "limbs"   # same picture, but metal
		skin(m, set_name)
	cache[n] = m
	return m
const G := {"glow_dusk": ["6a7cb0", .20], "glow_pane": ["3a5490", .16], "glow_lamp": ["ffb860", 2.4], "glow_win": ["f09a4e", .95], "glow_winblue": ["5478c8", .6], "glow_shop": ["d88a4c", .75], "glow_door": ["ffb070", .9],
	"glow_warm": ["ffb060", 1.6], "glow_bulb": ["ffd090", 1.8], "glow_neonred": ["ff3560", 1.7], "glow_neoncyan": ["48e0ff", 1.5], "glow_hush": ["2f55ff", 1.6], "glow_ember": ["ff8a3a", 2.0], "glow_lens": ["ffc060", 2.0], "glow_zenith": ["fff0c8", 1.8],
	"glow_flood": ["ffe4b0", 1.7], "glow_fuse": ["ff9a30", 2.4], "glow_amber": ["ff8a1c", 1.2]}

static func skin(m: ShaderMaterial, set_name: String) -> void:
	m.set_shader_parameter("tex_a", load("res://assets/tex/%s_a.png" % set_name)); m.set_shader_parameter("tex_n", load("res://assets/tex/%s_n.png" % set_name))

static func apply(root: Node, layer := 1) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var src := mi.mesh.surface_get_material(i)
			mi.set_surface_override_material(i, get_mat(src.resource_name if src else "iron"))
		mi.layers = layer
		if mi.name.contains("_line"):
			if layer == 1: mi.layers = 8
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## One named object out of a model file, with its outline.
static func pick(scene: PackedScene, n: String, layer := 1) -> Node3D:
	var src := scene.instantiate(); var out := Node3D.new(); out.name = n
	for mi: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
		if mi.name == n or mi.name == n + "_line":
			mi.owner = null; mi.get_parent().remove_child(mi); mi.transform = Transform3D.IDENTITY; out.add_child(mi)
	src.free()
	if out.get_child_count() == 0: push_error("No object " + n)
	apply(out, layer); return out
