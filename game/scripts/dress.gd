class_name Dress extends Node3D
## Furnishes Tinsel Row with scanned things (assets/real, made by assets_src/make_real.py from Poly Haven, CC0).
## Composed corners, not scatter. Repeats in the same stretch of street share one MultiMesh.
const ID := {"Escape": "modular_fire_escape", "Downpipe": "modular_metal_gutter", "Pipes": "modular_industrial_pipes_01", "Cables": "modular_electric_cables", "Duct": "modular_airduct_rectangular_01",
	"CanA": "metal_trash_can", "CanB": "metal_trash_can", "Lid": "metal_trash_can", "Bag": "trashbag", "Box": "cardboard_box_01", "Hydrant": "fire_hydrant", "Chest": "wooden_crate_01", "Trunk": "wooden_crate_02",
	"Tyre": "old_tyre", "Truck": "hand_truck", "Lamp": "industrial_wall_lamp", "Light": "security_light", "Rat": "street_rat", "Planter": "planter_box_01", "Car": "covered_car", "CaseA": "vintage_suitcase", "CaseB": "vintage_suitcase",
	"Ladder": "wooden_ladder", "Drum": "barrel_stove", "Bench": "painted_wooden_bench", "Can": "can_rusted", "Clock": "vintage_grandfather_clock_01", "Commode": "GothicCommode_01", "Rocker": "Rockingchair_01",
	"Barrel": "wine_barrel_01", "Stave": "wooden_barrels_01", "Staves": "wooden_barrels_01", "Bucket": "wooden_bucket_01", "Manhole": "water_manhole_cover"}
const WALL := ["Escape", "Downpipe", "Pipes", "Cables", "Duct", "Lamp", "Light"]        # hang on a wall: no shade on the ground, no collider
const FAR := ["Escape", "Downpipe", "Pipes", "Duct", "Car", "Clock", "Commode", "Barrel", "Drum", "CanA", "CanB"]   # seen from afar
const WET := ["Car", "Clock", "Commode", "Barrel", "CanA", "CanB", "Drum"]   # big enough to show in the wet road
const TINY := ["Can", "Rat", "Stave", "Staves", "Lid", "Manhole"]             # no cast shadow, gone at a distance
const SOLID := ["Car", "Clock", "Commode", "Barrel", "Drum", "CanA", "CanB", "Bench", "Rocker", "Hydrant", "Trunk", "Truck", "Ladder"]
const P := .14        # height of the pavement
const L := PI / 2     # faces the street from the left row
const R := -PI / 2    # and from the right row
# thing, x, height, z, turn, [lean forward, lean sideways, size]
const PLAN := [
	# opening view: oilskin shop on the left, tailor on the right
	["Barrel", -5.45, P, -5.1, .4], ["Barrel", -5.5, P, -5.95, 2.1], ["Bucket", -5.0, P, -5.75, .7], ["Bucket", -5.4, P + .85, -5.1, 1.9], ["Ladder", -5.45, P, -7.5, 0.0],
	["Lamp", -6.0, 2.62, -.35, L], ["Planter", -5.78, 4.70, -4.875, L, 0.0, 0.0, .8], ["Planter", -5.78, 4.70, -7.625, L, 0.0, 0.0, .8], 
	["Trunk", 5.45, P, -7.55, .06], ["Chest", 5.45, P + .46, -7.5, R + .2], ["Lamp", 6.0, 2.62, -5.75, R], ["Planter", 5.78, 4.70, -4.25, R, 0.0, 0.0, .8], ["Planter", 5.78, 4.70, -1.75, R, 0.0, 0.0, .8],
	# a car under its cover for the night: the first real cover on the road
	["Car", -2.5, 0.0, -12.1, .035], ["Can", -1.45, 0.0, -10.2, .3], ["Hydrant", 4.2, P, -13.2, R],
	# tea room
	["Bench", -5.62, P, -13.3, L], ["Planter", -5.7, P, -11.75, L], ["Planter", -5.7, P, -15.2, L], ["CaseB", -5.3, P, -14.25, 1.3],
	["Planter", -5.78, 4.70, -10.58, L, 0.0, 0.0, .8], ["Planter", -5.78, 4.70, -13.75, L, 0.0, 0.0, .8], ["Cables", -5.88, .40, -18.5, L],
	# noodle bar: empties by the door
	["CanA", 5.55, P, -18.55, .3], ["Box", 5.6, P, -17.9, .2], ["Bag", 5.05, P, -18.8, 1.0], ["Lamp", 6.0, 2.62, -18.3, R], ["Cables", 5.88, .40, -19.05, R],
	# radio shop: this evening's delivery, never taken in
	["Truck", 5.35, P, -20.35, R - .1], ["Box", 5.6, P, -22.75, 1.65], ["Box", 5.55, P, -23.2, 1.5], ["Box", 5.6, P + .34, -22.95, 1.75], ["Trunk", 5.6, P, -23.85, .05], ["Box", 5.55, P + .46, -23.65, 1.4], ["Box", 5.0, P, -23.05, .5], ["Chest", 5.6, P + .46, -24.1, R],
	["Escape", 6.0, 4.42, -24.5, R], ["Lamp", 6.0, 2.62, -29.35, R],
	# the pawnbroker's goods, put out and never fetched back
	["Clock", -5.66, P, -22.85, L + .05], ["Commode", -5.62, P, -23.95, L], ["CaseA", -5.6, P + 1.21, -23.75, L + .2], ["CaseB", -5.25, P, -24.75, L - .5], ["CaseA", -5.62, P, -24.85, L], ["Rocker", -5.35, P, -25.65, L - .45],
	["Lamp", -6.0, 2.62, -25.85, L],
	# rubbish corner at the mouth of the alley
	["CanA", -6.75, P, -31.45, .2], ["CanB", -7.5, P, -31.55, 1.1], ["Lid", -7.05, P, -30.98, 1.35, 0.0, .28], ["Bag", -6.95, P, -30.85, .4], ["Bag", -7.95, P, -31.05, 2.0], ["Bag", -8.25, P, -31.55, 3.4], ["Bag", -8.1, P + .36, -31.4, 5.0, .3, .2, .85],
	["Box", -7.4, P, -30.75, .7], ["Box", -6.3, P, -30.95, 1.9, 0.0, 0.0, .9], ["Tyre", -8.85, P + .01, -31.55, .12, -.28], ["Drum", -9.0, P, -30.9, 1.0], ["Tyre", -9.75, P, -31.6, 0.1, -.3], ["Staves", -6.5, P, -30.3, .9], ["Rat", -7.0, P, -30.25, 2.2], ["Can", -7.75, P, -30.3, .4], ["Can", -6.25, P, -30.35, .4, PI / 2],
	["Duct", -7.35, 4.0, -32.0, 0.0], ["Light", -8.6, 3.75, -32.0, 0.0], ["Pipes", -12.6, P, -32.0, 0.0], ["Downpipe", -14.5, P, -32.0, 0.0],
	["Pipes", -8.0, P, -28.0, PI], ["Drum", -13.0, P, -28.5, .6], ["CanB", -12.3, P, -28.45, 2.6], ["Bag", -11.7, P, -28.4, 1.2], ["Cables", -11.0, .4, -28.0, PI],
	# fishmonger
	["Barrel", -5.5, P, -33.75, .9], ["Barrel", -5.45, P, -34.6, 2.6], ["Bucket", -5.0, P, -34.15, 1.9], ["Chest", -5.6, P, -35.6, L], ["Downpipe", -5.86, P, -32.2, L], ["Planter", -5.78, 4.70, -33.25, L, 0.0, 0.0, .8], ["Planter", -5.78, 4.70, -38.25, L, 0.0, 0.0, .8],
	# chemist: crates for the back room
	["Trunk", 5.55, P, -35.75, 0.0], ["Chest", 5.55, P + .46, -35.7, R + .1], ["Box", 5.55, P, -34.9, 1.5], ["Box", 5.6, P + .34, -34.95, 1.2], ["Barrel", 5.5, P, -38.0, 1.4], ["Bucket", 5.1, P, -38.5, 0.0], ["Cables", 5.88, .40, -30.5, R], ["Lamp", 6.0, 2.62, -32.1, R],
	["Planter", 5.78, 4.70, -34.1, R, 0.0, 0.0, .8], ["Planter", 5.78, 4.70, -36.9, R, 0.0, 0.0, .8],
	# bait and rope, loans, hotel
	["Escape", -6.0, 4.42, -47.5, L], ["Barrel", -5.45, P, -47.2, .2], ["Barrel", -5.5, P, -48.05, 1.2], ["Barrel", -5.0, P, -47.75, 2.2], ["Staves", -4.9, P, -46.6, .8], ["Stave", -4.6, P, -46.9, 1.9], ["Lamp", -6.0, 2.62, -44.25, L],
	["Bench", 5.65, P, -48.6, R], ["CaseB", 5.3, P, -49.6, 1.8], ["CaseA", 5.6, P, -49.75, R], ["Hydrant", 4.2, P, -44.0, R], ["Lamp", 6.0, 2.62, -50.85, R], ["CanB", 5.6, P, -52.4, .4], ["Bag", 5.0, P, -52.45, 1.4],
	# the road
	["Manhole", .6, -.05, -15.0, .4, 0.0, 0.0, 1.22], ["Manhole", -.8, -.05, -38.0, 1.4, 0.0, 0.0, 1.22], ["Rat", 3.3, 0.0, -21.0, .2], ["Rat", -9.8, P, -30.6, 1.9]]
const SMALL_LIGHTS := [[-8.6, 3.35, -31.45, "ffb46a", 1.3, 5.0], [-5.75, 2.55, -25.85, "ffb46a", .8, 3.4], [5.75, 2.55, -18.3, "ffb46a", .7, 3.2]]
# one block for a whole heap, so nobody wedges himself between its pieces: middle and size
const HEAPS := [[-7.9, .5, -31.55, 3.2, .72, .85], [-9.05, .5, -31.45, .9, .72, 1.05], [5.62, .5, -23.45, .7, .72, 1.9], [5.6, .5, -35.4, .65, .72, 1.6]]
static var shelf := {}
var tris := 0
var nodes := 0

func _init() -> void: name = "Dress"

func _ready() -> void:
	var groups := {}
	for q: Array in PLAN: _put(groups, q)
	_litter(groups)
	for k: String in groups: _group(k.get_slice(":", 0), groups[k], k.ends_with("lit"))
	_contact(groups)
	for h: Array in HEAPS: _block(Vector3(h[0], h[1], h[2]), Vector3(h[3], h[4], h[5]))
	# The houses are hollow for the path finder: whoever stands close to a wall behind a prop could be sent inside.
	# Three floors per house, too low to stand between, close that off.
	for b: Array in JSON.parse_string(FileAccess.get_file_as_string("res://assets/layout.json")):
		for y: float in [.9, 1.9, 2.9]: _block(Vector3(b[0], y, b[2]), Vector3(b[3] - .1, .1, b[5] - .1))
	for l: Array in SMALL_LIGHTS:
		var o := OmniLight3D.new()
		o.position = Vector3(l[0], l[1], l[2]); o.light_color = Color(l[3]); o.light_energy = l[4]; o.omni_range = l[5]
		add_child(o)

func _put(groups: Dictionary, q: Array) -> void:
	var b := Basis(Vector3.UP, q[4])
	if q.size() > 5: b = b * Basis(Vector3.RIGHT, q[5])
	if q.size() > 6: b = b * Basis(Vector3.BACK, q[6])
	if q.size() > 7: b = b.scaled(Vector3.ONE * q[7])
	var t := Transform3D(b, Vector3(q[1], q[2], q[3]))
	var lit := false
	if q[0] == "Lamp":
		for l: Array in SMALL_LIGHTS: lit = lit or absf(l[2] - q[3]) < .1
	var k := "%s:%d%s" % [q[0], int(-q[3] / 14.0), "lit" if lit else ""]
	if not groups.has(k): groups[k] = []
	groups[k].append(t)
	if q[0] in SOLID: _solid(q[0], t)

## Rusty tins and barrel staves where rain carries them: against the kerb, in little drifts.
func _litter(groups: Dictionary) -> void:
	var r := RandomNumberGenerator.new(); r.seed = 7
	for c: Array in [[-1, 8.8], [1, 6.5], [1, 19.5], [-1, 24.0], [1, 28.5], [-1, 36.2], [1, 41.0], [-1, 48.5]]:
		for i in 3 + r.randi() % 3:
			var at := [c[0] * r.randf_range(3.28, 3.44), .055, -c[1] + r.randfn(0, .55)]
			_put(groups, ["Can", at[0], at[1], at[2], r.randf() * TAU, PI / 2, 0.0, r.randf_range(.8, 1.05)])
		_put(groups, ["Stave", c[0] * 3.3, 0.0, -c[1] + r.randfn(0, .8), r.randf_range(-.5, .5)])

static func _shelf(n: String) -> Dictionary:
	if not shelf.has(ID[n]):
		var src: Node = load("res://assets/real/%s.glb" % ID[n]).instantiate(); var d := {}
		for m: MeshInstance3D in src.find_children("*", "MeshInstance3D", true, false):
			var mesh: Mesh = m.mesh.duplicate()
			for i in mesh.get_surface_count(): mesh.surface_set_material(i, Mats.get_mat(m.mesh.surface_get_material(i).resource_name))
			d[String(m.name)] = mesh
		src.free(); shelf[ID[n]] = d
	return shelf[ID[n]]

func _group(n: String, at: Array, lit := false) -> void:
	var meshes := _shelf(n)
	if n == "Lamp" and not lit:                        # most wall lamps are out: dark glass
		meshes = meshes.duplicate(); meshes[n] = meshes[n].duplicate()
		meshes[n].surface_set_material(meshes[n].get_surface_count() - 1, Mats.get_mat("glass_dark"))
	var mid := Vector3.ZERO
	for t: Transform3D in at: mid += t.origin / at.size()
	for part: String in [n, n + "_line"]:
		if not meshes.has(part): continue
		var line := part != n
		var g: GeometryInstance3D
		if at.size() == 1:
			g = MeshInstance3D.new(); g.mesh = meshes[part]; g.transform = at[0]
		else:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = meshes[part]; mm.instance_count = at.size()
			for i in at.size(): mm.set_instance_transform(i, Transform3D(at[i].basis, at[i].origin - mid))
			g = MultiMeshInstance3D.new(); g.multimesh = mm; g.position = mid
		g.name = part + "_%d" % nodes
		g.layers = 8 if line else 1 if n in WET else 16          # 8 ink shells, 16 things the wet road does not mirror
		if line or n in TINY or n in ["Lamp", "Light", "Cables", "Planter", "Downpipe", "Pipes", "Escape"]: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n in TINY: g.visibility_range_end = 20.0
		elif line: g.visibility_range_end = 24.0
		elif not n in FAR: g.visibility_range_end = 48.0
		add_child(g); nodes += 1
		for i in meshes[part].get_surface_count(): tris += meshes[part].surface_get_array_index_len(i) / 3 * at.size()
	
func _block(p: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new(); b.add_to_group("solid"); b.position = p
	var c := CollisionShape3D.new(); c.shape = BoxShape3D.new(); c.shape.size = size
	b.add_child(c); add_child(b)

func _solid(n: String, t: Transform3D) -> void:
	var box: AABB = _shelf(n)[n].get_aabb()
	var b := StaticBody3D.new(); b.add_to_group("solid"); b.transform = Transform3D(t.basis.orthonormalized(), t * box.get_center())
	var c := CollisionShape3D.new()
	if n in ["Barrel", "Drum", "CanA", "CanB", "Hydrant"]:
		c.shape = CylinderShape3D.new(); c.shape.radius = minf(box.size.x, box.size.z) * .5; c.shape.height = box.size.y
	else:
		c.shape = BoxShape3D.new(); c.shape.size = box.size
	b.add_child(c); add_child(b)

## Soft dark patch under everything that stands on the ground, so nothing seems to float. One draw.
func _contact(groups: Dictionary) -> void:
	var all: Array[Transform3D] = []
	for k: String in groups:
		var n := k.get_slice(":", 0)
		if n in WALL or n in ["Manhole", "Can"]: continue
		var s: Vector3 = _shelf(n)[n].get_aabb().size
		for t: Transform3D in groups[k]:
			if absf(t.origin.y - P) > .02 and absf(t.origin.y) > .02: continue
			var b := Basis(Vector3.UP, t.basis.get_euler().y).scaled_local(Vector3(s.x * 1.35 + .12, 1, s.z * 1.35 + .12))
			all.append(Transform3D(b, Vector3(t.origin.x, t.origin.y + .008, t.origin.z)))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = PlaneMesh.new(); mm.mesh.size = Vector2.ONE; mm.instance_count = all.size()
	for i in all.size(): mm.set_instance_transform(i, all[i])
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;\nvoid fragment() { vec2 p = abs(UV * 2.0 - 1.0); float d = 1.0 - smoothstep(0.45, 1.0, pow(pow(p.x, 3.0) + pow(p.y, 3.0), 0.333)); ALBEDO = vec3(1.0 - d * 0.62); }"
	var m := ShaderMaterial.new(); m.shader = sh
	var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.material_override = m; g.layers = 2; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.name = "Contact"
	add_child(g); nodes += 1; tris += all.size() * 2
