class_name Dress extends Node3D
## Furnishes Tinsel Row with scanned things (assets/real, made by assets_src/make_real.py from Poly Haven, CC0).
## Composed corners, not scatter. Repeats in the same stretch of street share one MultiMesh.
## With a game around it everything a claw can lift is a Prop that stands frozen until it is touched, and the rest answers to blows (fixed.gd).
const Fixed := preload("res://scripts/fixed.gd")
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
# shops with glass on the street: side, from, to
const SHOPS := [[-1, -2.0, 9.0], [-1, 9.0, 18.5], [-1, 42.0, 53.0], [1, -2.0, 8.0], [1, 8.0, 19.0], [1, 19.0, 30.0], [1, 41.0, 53.0]]
const AWNINGS := ["L1", "L2", "L4", "R2", "R4"]          # houses with an awning
static var shelf := {}
static var me: Dress
static var looks := {}
var game: Game
var fixed: Array = []
var heaps: Array = []                      # the blocks of HEAPS while they stand
var near: Array[Prop] = []                 # loose things round the player, renewed five times a second
var late: Array[Prop] = []                 # came to rest where somebody stands
var nav: NavigationRegion3D
var ground: NavigationMeshSourceGeometryData3D
var dirty := 0.0                           # seconds until the path finder looks again
var baking := false
var bakes := 0
var tick := 0.0
var shaded := false
var patches: MultiMesh
var stood := {}                            # group -> its things, in order
var small: Array[OmniLight3D] = []
var scars: Array[Decal] = []
var scar_i := 0
var see_through: Array[RID] = []
var cutting := false
var tris := 0
var nodes := 0

func _init() -> void: name = "Dress"

func _ready() -> void:
	var groups := {}
	for q: Array in PLAN: _put(groups, q)
	me = self
	_litter(groups)
	if game: _gear()
	for k: String in groups: _group(k.get_slice(":", 0), groups[k], k.ends_with("lit"))
	_contact(groups)
	for h: Array in HEAPS: heaps.append(_block(Vector3(h[0], h[1], h[2]), Vector3(h[3], h[4], h[5]), game == null))
	if game: _heaps()
	# The houses are hollow for the path finder: whoever stands close to a wall behind a prop could be sent inside.
	# Three floors per house, too low to stand between, close that off.
	for b: Array in JSON.parse_string(FileAccess.get_file_as_string("res://assets/layout.json")):
		for y: float in [.9, 1.9, 2.9]: _block(Vector3(b[0], y, b[2]), Vector3(b[3] - .1, .1, b[5] - .1))
	for l: Array in SMALL_LIGHTS:
		var o := OmniLight3D.new()
		o.position = Vector3(l[0], l[1], l[2]); o.light_color = Color(l[3]); o.light_energy = l[4]; o.omni_range = l[5]
		add_child(o)
		small.append(o)
	if game:
		_windows()
		_awnings()
		_scars()
	set_physics_process(game != null)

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
	if q[0] in SOLID and game == null: _solid(q[0], t)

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
	if game and n in ["Car", "Hydrant"]:
		for t: Transform3D in at: _thing(n, t)
		return
	var loose := game != null and Prop.STUFF.has(n)
	var shown: Array = []
	if n == "Lamp" and not lit:                        # most wall lamps are out: dark glass
		meshes = meshes.duplicate(); meshes[n] = meshes[n].duplicate()
		meshes[n].surface_set_material(meshes[n].get_surface_count() - 1, Mats.get_mat("glass_dark"))
	var mid := Vector3.ZERO
	for t: Transform3D in at: mid += t.origin / at.size()
	for part: String in [n, n + "_line"]:
		if not meshes.has(part): continue
		var line := part != n
		var g: GeometryInstance3D
		if at.size() == 1 and not loose:
			g = MeshInstance3D.new(); g.mesh = meshes[part]; g.transform = at[0]
		else:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = meshes[part]; mm.instance_count = at.size()
			for i in at.size(): mm.set_instance_transform(i, Transform3D(at[i].basis, at[i].origin - mid))
			g = MultiMeshInstance3D.new(); g.multimesh = mm; g.position = mid
			shown.append(g)
		g.name = part + "_%d" % nodes
		g.layers = 8 if line else 1 if n in WET else 16          # 8 ink shells, 16 things the wet road does not mirror
		if line or n in TINY or n in ["Lamp", "Light", "Cables", "Planter", "Downpipe", "Pipes", "Escape"]: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if n in TINY: g.visibility_range_end = 20.0
		elif line: g.visibility_range_end = 24.0
		elif not n in FAR: g.visibility_range_end = 48.0
		add_child(g); nodes += 1
		for i in meshes[part].get_surface_count(): tris += meshes[part].surface_get_array_index_len(i) / 3 * at.size()
	if not loose: return
	var key := "%s:%d" % [n, int(-at[0].origin.z / 14.0)]
	if not stood.has(key): stood[key] = []
	for i in at.size():
		stood[key].append(Prop.stand(n, at[i], game, shown.map(func(g: Node) -> Array: return [g, i])))

func _block(p: Vector3, size: Vector3, solid := true) -> StaticBody3D:
	var b := StaticBody3D.new(); b.position = p
	if solid: b.add_to_group("solid")
	var c := CollisionShape3D.new(); c.shape = BoxShape3D.new(); c.shape.size = size
	b.add_child(c); add_child(b); return b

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
		for j in groups[k].size():
			var t: Transform3D = groups[k][j]
			if absf(t.origin.y - P) > .02 and absf(t.origin.y) > .02: continue
			var b := Basis(Vector3.UP, t.basis.get_euler().y).scaled_local(Vector3(s.x * 1.35 + .12, 1, s.z * 1.35 + .12))
			if stood.has(k.trim_suffix("lit")): stood[k.trim_suffix("lit")][j].patch = all.size()
			all.append(Transform3D(b, Vector3(t.origin.x, t.origin.y + .008, t.origin.z)))
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = PlaneMesh.new(); mm.mesh.size = Vector2.ONE; mm.instance_count = all.size()
	for i in all.size(): mm.set_instance_transform(i, all[i])
	patches = mm
	var sh := Shader.new()
	sh.code = "shader_type spatial; render_mode unshaded, blend_mul, depth_draw_never, shadows_disabled, fog_disabled;\nvoid fragment() { vec2 p = abs(UV * 2.0 - 1.0); float d = 1.0 - smoothstep(0.45, 1.0, pow(pow(p.x, 3.0) + pow(p.y, 3.0), 0.333)); ALBEDO = vec3(1.0 - d * 0.62); }"
	var m := ShaderMaterial.new(); m.shader = sh
	var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.material_override = m; g.layers = 2; g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; g.name = "Contact"
	add_child(g); nodes += 1; tris += all.size() * 2

# ---------------------------------------------------------------- everything below: the street answers
## The pieces made by ourselves: stalls, skip, cabinets, barriers, bollards.
func _gear() -> void:
	for f: Array in [["Stall", -4.75, -20.8, PI / 2, Vector3(2.6, 2.2, 1.3)], ["Stall", 4.7, -26.0, -PI / 2, Vector3(2.6, 2.2, 1.3)], ["Skip", -15.2, -28.9, 0.0, Vector3(1.9, 1.3, 1.2)], ["Cabinet", 5.45, -9.8, -PI / 2, Vector3(.8, 1.4, .5)], ["Cabinet", -5.45, -39.0, PI / 2, Vector3(.8, 1.4, .5)]]:
		var x := _fixed(f[0], Transform3D(Basis(Vector3.UP, f[3]), Vector3(f[1], P if absf(f[1]) > 3.7 else 0.0, f[2])), AABB(Vector3(-f[4].x * .5, 0, -f[4].z * .5), f[4]))
		var g := Mats.pick(Prop.GEAR, f[0])
		x.add_child(g)
		if f[0] != "Stall":
			x.block(f[4], Vector3(0, f[4].y * .5, 0))
			x.solid.add_to_group("solid")
		else:
			x.stand()
			if not Prop.plans.has("Stall"): Prop.plan("Stall", g)
			x.parts = Prop.plans["Stall"]
	for z in [-4.5, -11.0, -29.0, -31.0, -49.5]:
		for side in [-3.95, 3.95]:
			if z in [-29.0, -31.0] and side > 0: continue
			var x := _fixed("Bollard", Transform3D(Basis.IDENTITY, Vector3(side, P, z)), AABB(Vector3(-.12, 0, -.12), Vector3(.24, 1, .24)))
			x.add_child(Mats.pick(Prop.GEAR, "Bollard"))
			x.block(Vector3(.24, 1, .24), Vector3(0, .5, 0), true)
			x.solid.add_to_group("solid")
	for l: Array in Street.LAMPS: _fixed("Post", Transform3D(Basis.IDENTITY, Vector3(l[0], P, l[1])), AABB(Vector3(-.09, 0, -.09), Vector3(.18, 3.4, .18)))
	for b: Array in [[-1.7, -17.6, .25], [1.9, -39.8, -.2]]:
		var p := Prop.new()
		p.kind = "Barrier"
		p.game = game
		p.transform = Transform3D(Basis(Vector3.UP, b[2]), Vector3(b[0], .525, b[1]))
		p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
		p.freeze = true
		game.loose.add_child(p)

func _fixed(k: String, t: Transform3D, box: AABB) -> Fixed:
	var x := Fixed.new()
	x.kind = k; x.dress = self; x.transform = t; x.box = box; x.name = "%s_%d" % [k, fixed.size()]
	add_child(x)
	fixed.append(x)
	return x

func _thing(n: String, t: Transform3D) -> void:
	var s := _shelf(n)
	var box: AABB = s[n].get_aabb()
	var x := _fixed(n, t, box)
	for part: String in [n, n + "_line"]:
		var g := MeshInstance3D.new()
		g.name = part
		g.mesh = s[part]
		g.layers = 8 if part != n else 1 if n in WET else 16
		if part != n: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = 24.0 if part != n else 0.0 if n in FAR else 48.0
		x.add_child(g)
		x.meshes.append(g)
	x.block(box.size, box.get_center(), n == "Hydrant")
	if n == "Car":
		if not Prop.plans.has(n): Prop.plan(n, x)
		x.parts = Prop.plans[n]
	else:
		x.solid.add_to_group("solid")
		x.plumb()

func _windows() -> void:
	for s: Array in SHOPS:
		var W: float = s[2] - s[1]
		var from := -W / 2 + 2.425
		var to := W / 2 - .65
		var n := maxi(2, roundi((to - from) / 1.1))
		for i in n:
			var lx := from + (i + .5) * (to - from) / n
			_pane(Vector3(s[0] * 6.2, P + 1.825, -(s[1] + s[2]) / 2 + s[0] * lx), -s[0] * PI / 2, Vector2((to - from) / n - .06, 2.12))
	for side in [-4.0, 4.0]:
		for i in 3: _pane(Vector3(side - .913 + i * .913, P + 2.0, -53.26), 0, Vector2(.86, 2.1))

func _pane(at: Vector3, turn: float, size: Vector2) -> void:
	_fixed("Window", Transform3D(Basis(Vector3.UP, turn), at), AABB(Vector3(-size.x / 2, -size.y / 2, -.05), Vector3(size.x, size.y, .25)))

## Reads what the first cut will need, while the street loads.
func _awnings() -> void:
	for a: String in AWNINGS:
		var house := get_parent().find_child(a, true, false) as MeshInstance3D
		if house == null: continue
		var parts: Array = []
		for i in house.mesh.get_surface_count():
			var m := house.mesh.surface_get_material(i)
			if m == null or not m.resource_name.begins_with("awning"): continue
			var cloth := ArrayMesh.new()
			cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, house.mesh.surface_get_arrays(i))
			parts.append_array(Prop.Slicer.read(cloth, false, [Mats.get_mat(m.resource_name)]))
		if parts.is_empty(): continue
		var box := AABB(parts[0].v[0], Vector3.ZERO)
		for p: Dictionary in parts:
			for v: Vector3 in p.v: box = box.expand(v)
		var x := _fixed("Awning", Transform3D.IDENTITY, box)
		x.parts = parts
		x.meshes = [house, get_parent().find_child(a + "_line", true, false), null] as Array[MeshInstance3D]
		x.src = [x.meshes[1].mesh.surface_get_arrays(0), []]

## The shadow bodies of the houses are made after us (Lean.still), so they are read at the first moment of the game.
func _shades() -> void:
	for x: Node in fixed:
		if x.kind != "Awning": continue
		var s := x.meshes[0].get_node_or_null("Shade") as MeshInstance3D
		if s and s.mesh:
			x.meshes[2] = s
			x.src[1] = s.mesh.surface_get_arrays(0)

var _none: ShaderMaterial
func nothing() -> ShaderMaterial:
	if _none == null:
		_none = ShaderMaterial.new(); _none.shader = Shader.new()
		_none.shader.code = "shader_type spatial; render_mode unshaded, shadows_disabled; void vertex() { VERTEX = vec3(0.0); } void fragment() { discard; }"
	return _none

var _glass: StandardMaterial3D
func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.vertex_color_use_as_albedo = true
		_glass.vertex_color_is_srgb = true
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass

func forget(x: Node, stays := false) -> void:
	fixed.erase(x)
	if not stays:
		x.queue_free()
		stir()

# ---------------------------------------------------------------- loose things and the path finder
func _heaps() -> void:
	for i in heaps.size():
		heaps[i].set_meta("heap", i)
		var h: Array = HEAPS[i]
		var box := AABB(Vector3(h[0] - h[3] / 2, 0, h[2] - h[5] / 2), Vector3(h[3], 2.2, h[5])).grow(.25)
		for p in game.props:
			if p.freeze and box.has_point(p.global_position): p.heap = i

func _open(i: int) -> void:
	if heaps[i] == null: return
	heaps[i].queue_free()
	heaps[i] = null
	for p in game.props:
		if p.heap == i: p.heap = -1
	stir()

## Something flew against a heap or a wall.
func struck(b: Node, at: Vector3, v: Vector3, weight: float) -> void:
	if b.has_meta("heap"):
		_open(b.get_meta("heap"))
		for p: Prop in game.props.duplicate():
			if p.freeze and p.global_position.distance_to(at) < p.wide + .55: p.struck(v * .7, weight)
	elif absf(at.x) > 4.6 or at.z < -51.5:
		for x: Node in fixed.duplicate():
			if x.kind == "Window" and x.gap(at) < .75: x.struck(at, v, weight)

## A thing leaves the place where it stood since the beginning.
func left(p: Prop) -> void:
	if p.patch >= 0: patches.set_instance_transform(p.patch, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	if p.heap >= 0: _open(p.heap)
	if p.kind == "Lamp":
		for o in small:
			if o.global_position.distance_to(p.global_position) < .8 and o.visible:
				o.visible = false
				Fx.burst(p.global_position, Vector3.DOWN, 12, Color("ffd890"), 3, .6)
				Fx.play("glass", p.global_position, -8)
	var top := p.global_position.y + p._half()
	for q: Prop in game.props.duplicate():
		if q == p or not q.freeze or absf(q.bottom() - top) > .14: continue
		var o := q.global_position - p.global_position
		o.y = 0
		if o.length() < (maxf(p.room.x, p.room.z) + minf(q.room.x, q.room.z)) * .5: q.loosen()
	if p.bars: stir()

## A big thing lies still: from now on it is as good as a wall, unless somebody stands in it.
func settle(p: Prop) -> void:
	var r := maxf(p.room.x, p.room.z) * .5 + .45
	for e: Node3D in [game.player as Node3D] + Array(game.men, TYPE_NIL, &"", null):
		var o := e.global_position - p.global_position
		if Vector2(o.x, o.z).length() < r and absf(o.y) < 2:
			if not late.has(p): late.append(p)
			return
	p.rested = true
	p.collision_layer = 3
	stir()

func stir() -> void:
	dirty = maxf(dirty, .45)
	sight.call_deferred()

## The claw must see what it grabs: big things at rest are world, but not for its line of sight.
func sight() -> void:
	var no: Array[RID] = []
	for p in game.props:
		if p.rested and p.bars: no.append(p.get_rid())
	for h: Variant in heaps:
		if h: no.append(h.get_rid())
	game.player.ray.exclude = no
	see_through = no
	cutting = false

## The arms keep clear of barrels and stalls, but a cut goes through them: for its short time the Fan does not mind wood and tin.
func _edge(on: bool) -> void:
	cutting = on
	var eye: RayCast3D = game.player.limbs.eye
	eye.clear_exceptions()
	if not on: return
	for r in see_through: eye.add_exception_rid(r)
	for x: Node in fixed:
		if x.kind == "Stall": eye.add_exception_rid(x.solid.get_rid())

func _boxes() -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in heaps.size():
		if heaps[i]: _box_faces(out, heaps[i].transform, Vector3(HEAPS[i][3], HEAPS[i][4], HEAPS[i][5]))
	for x: Node in fixed:
		if x.kind in ["Car", "Stall"]: _box_faces(out, x.global_transform * Transform3D(Basis.IDENTITY, x.box.get_center()), x.box.size)
	for p in game.props:
		if p.bars and p.rested and not p.broken: _box_faces(out, p.global_transform, p.room)
	return out

static func _box_faces(out: PackedVector3Array, t: Transform3D, s: Vector3) -> void:
	var c: Array[Vector3] = []
	for i in 8: c.append(t * (Vector3(float(i & 1) - .5, float(i >> 1 & 1) - .5, float(i >> 2 & 1) - .5) * s))
	for q: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]: out.append_array(PackedVector3Array([c[q[0]], c[q[2]], c[q[1]], c[q[0]], c[q[3]], c[q[2]]]))

## The street without its loose things is read once; after that only their boxes change, and the work is done beside the game.
func paths(region: NavigationRegion3D, wait := true) -> void:
	nav = region
	if ground == null:
		ground = NavigationMeshSourceGeometryData3D.new()
		NavigationServer3D.parse_source_geometry_data(nav.navigation_mesh, ground, nav)
	var src := NavigationMeshSourceGeometryData3D.new()
	src.merge(ground)
	src.add_faces(_boxes(), Transform3D.IDENTITY)
	var nm: NavigationMesh = nav.navigation_mesh.duplicate()
	bakes += 1
	if wait:
		NavigationServer3D.bake_from_source_geometry_data(nm, src)
		nav.navigation_mesh = nm
		return
	baking = true
	NavigationServer3D.bake_from_source_geometry_data_async(nm, src, _baked.bind(nm))

func _baked(nm: NavigationMesh) -> void:
	baking = false
	if is_inside_tree(): nav.navigation_mesh = nm

func _physics_process(d: float) -> void:
	if cutting != (game.player.slash_t >= 0): _edge(not cutting)
	for e in game.fallen:                          # a man flying through the furniture
		if e.lying or e.st > 3 or not e.bones.has("chest"): continue
		var v: Vector3 = e.bones.chest.linear_velocity
		if v.length() < 3: continue
		var c: Vector3 = e.bones.chest.global_position
		for p: Prop in game.props.duplicate():
			if p.held or p.broken or p.age > 0 and not p.freeze or p.quiet > 0: continue
			var o := p.global_position - c
			if o.length() < .62 + p.wide + v.length() * .012 and o.dot(v) > 0:
				p.struck(v * .8, 70)
				p.quiet = .3
		for x: Node in fixed.duplicate():
			if x.kind != "Post" and x.gap(c) < (.85 if x.kind == "Window" else .55): x.struck(c, v, 60)
	tick -= d
	if tick > 0: return
	tick = .2
	if not shaded:
		shaded = true
		sight()
		_shades()
	near.clear()
	var at := game.player.global_position
	for p in game.props:
		if p.global_position.distance_squared_to(at) < 9: near.append(p)
	for p in late.duplicate():
		late.erase(p)
		if is_instance_valid(p) and p.sleeping and not p.held: settle(p)
	Prop.sweep(game.player.cam)
	if dirty > 0 and nav:
		dirty -= .2
		if dirty <= 0:
			if baking: dirty = .2
			else: paths(nav, game.auto)

# ---------------------------------------------------------------- marks
func _scars() -> void:
	for i in 24:
		var q := Decal.new()
		q.visible = false
		q.cull_mask = 0xFFFFF & ~4                # not on your own limbs and gun
		q.upper_fade = .01
		q.lower_fade = .01
		q.distance_fade_enabled = true
		q.distance_fade_begin = 22
		q.distance_fade_length = 6
		add_child(q)
		scars.append(q)
	for k in ["metal", "cloth", "stone", "hole", "dent"]: _look(k)

## Drawn once by sums: a dark slit with a raw edge, frayed on cloth and paper, dusty on stone.
static func _look(k: String) -> Texture2D:
	if looks.has(k): return looks[k]
	var wide := 64 if k in ["hole", "dent"] else 256
	var im := Image.create(wide, 64, false, Image.FORMAT_RGBA8)
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = .05
	var rim: Color = {"metal": Color(.80, .86, .95), "cloth": Color(.62, .60, .55), "stone": Color(.55, .54, .52), "hole": Color(.6, .62, .66), "dent": Color(.05, .06, .09)}[k]
	for x in wide:
		for y in 64:
			var u := (x + .5) / wide * 2 - 1
			var v := (y + .5) / 32.0 - 1
			var r := n.get_noise_2d(x, y * 2)
			var c := Color(rim, 0)
			if k == "hole" or k == "dent":
				var l := Vector2(u, v).length() + r * .18
				if k == "dent": c = Color(rim, smoothstep(.95, .3, l) * .55)
				elif l < .34: c = Color(.01, .012, .02, 1)
				else: c = Color(rim, smoothstep(.72, .5, l) * .8)
			else:
				var w := pow(maxf(0, 1 - u * u), .7) * (1.0 + .25 * sin(u * 5))
				var mid := .10 * sin(u * 2.6) + (n.get_noise_1d(x * 1.5) * .10 if k != "metal" else 0.0)
				var l := absf(v - mid) / maxf(.001, w)
				var rag := r * (.5 if k == "cloth" else .22 if k == "stone" else .08)
				if l < (.16 if k == "metal" else .24) + rag * .4: c = Color(.008, .010, .02, 1)
				elif l < (.30 if k == "metal" else .52) + rag: c = Color(rim * (.75 + r), .95)
				elif l < .8 + rag: c = Color(rim * .5, clampf(.35 * (.8 + rag - l) / .5, 0, 1))
			im.set_pixel(x, y, c)
	im.generate_mipmaps()
	looks[k] = ImageTexture.create_from_image(im)
	return looks[k]

# ---------------------------------------------------------------- contract with the limbs (docs/LIMBS.md)
## A blow of the Fan met whatever stands fast near this point. Says what it was: "", iron, cloth, wood, glass.
static func slash(at: Vector3, normal: Vector3, dir: Vector3, reach := 1.2) -> String:
	if not is_instance_valid(me): return ""
	var got := ""
	for x: Node in me.fixed.duplicate():
		if x.gap(at) < reach * (.75 if x.kind == "Window" else .3 if x.kind == "Awning" else .5):
			var g: String = x.slash(at, normal, dir)
			if got == "" or g == "iron": got = g
	return got

static func shot(at: Vector3, normal: Vector3) -> void:
	if not is_instance_valid(me): return
	for x: Node in me.fixed.duplicate():
		if x.kind == "Window" and x.gap(at) < .3:
			x.struck(at, -normal * 9, 1)
			return
		if x.kind == "Hydrant" and x.gap(at) < .06: x._burst()
	scar(at, normal, Vector3.UP, .10, "hole")

static func scar(at: Vector3, normal: Vector3, along: Vector3, length := .6, look := "metal", deep := .5) -> void:
	if not is_instance_valid(me) or me.scars.is_empty(): return
	var q := me.scars[me.scar_i]
	me.scar_i = (me.scar_i + 1) % me.scars.size()
	var y := normal.normalized()
	var x := along - y * along.dot(y)
	x = x.normalized() if x.length() > .05 else y.cross(Vector3.RIGHT if absf(y.x) < .8 else Vector3.UP).normalized()
	q.texture_albedo = _look(look)
	q.size = Vector3(length, deep, length if look in ["hole", "dent"] else minf(.16, length * .28))
	q.global_transform = Transform3D(Basis(x, y, x.cross(y)), at)
	q.visible = true
