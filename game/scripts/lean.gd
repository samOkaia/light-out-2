class_name Lean
## Makes a man cheap to draw without a visible difference, once per model while loading.
## The scanned bodies arrive with every picture seam cut open, so the importer cannot thin them for the distance. Here:
## - body: the same mesh, plus coarser versions the engine takes when the difference is under a pixel
## - outline shell: seams welded (a quarter of the points to move) plus the same coarser versions
## - shadow: one light closed body for all shadow pictures, instead of every buckle in every one of them
const STEPS: Array[float] = [.013, .024, .045, .08]      # metres: size of the cubes that become one point
const SHADE := .028
static var kept := {}                      # model file -> {mesh name: mesh, "shade": mesh, "off": the parts that can come off, "caps": torn ends}
static var plain: StandardMaterial3D
static var dark: ShaderMaterial            # the men's shadow body: knows which parts are off
static var own := {}                       # material name -> the men's version of it

static func dress(model: Node3D, file: String, meshes: Array[MeshInstance3D]) -> void:
	if not kept.has(file):
		kept[file] = _make(meshes)
		Parts.caps(kept[file])
	var k: Dictionary = kept[file]
	if not k.has("shade"): return
	for m in meshes.duplicate():
		if k.has(m.name): m.mesh = k[m.name]
		if String(m.name).contains("Clockman") or String(m.name).contains("_line"): m.set_surface_override_material(0, flesh(m.get_active_material(0)))
	var src := meshes[0]
	for m in meshes.duplicate():             # what sits on the head and what hangs on the hand: apart, because they can part
		if m.name != "Own": continue
		var t := MeshInstance3D.new()
		t.name = "OwnGun"
		m.get_parent().add_child(t)
		t.skin = m.skin
		t.skeleton = m.skeleton
		t.transform = m.transform
		t.layers = m.layers
		t.mesh = k.OwnGun
		for i in t.mesh.get_surface_count(): t.set_surface_override_material(i, Mats.get_mat(k.names[t.mesh.get_instance_id()][i]))
		for i in m.mesh.get_surface_count(): m.set_surface_override_material(i, Mats.get_mat(k.names[m.mesh.get_instance_id()][i]))
		meshes.append(t)
	var s := MeshInstance3D.new()
	s.name = "Shade"
	s.mesh = k.shade
	s.skin = src.skin
	s.material_override = dark
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	src.get_parent().add_child(s)
	s.transform = src.transform
	s.skeleton = src.skeleton
	for m in meshes: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	meshes.append(s)

## The men's version of a material: the same, but parts can be off and blood can be on.
static func flesh(m: Material) -> Material:
	if own.has(m): return own[m]
	if own.values().has(m): return m
	var o: ShaderMaterial = m.duplicate()
	o.shader = preload("res://shaders/man_line.gdshader") if (m as ShaderMaterial).shader == Mats.LINE else preload("res://shaders/man.gdshader")
	own[m] = o
	return o

## Still things: all parts of one object become a single dark body for the shadow pictures. Same shape, a tenth of the calls.
static func still(root: Node) -> void:
	if plain == null: plain = StandardMaterial3D.new()
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if m.cast_shadow not in [GeometryInstance3D.SHADOW_CASTING_SETTING_ON, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY] or not m.mesh is ArrayMesh or m.mesh.get_surface_count() < 2 or m.skin != null: continue
		var id := m.mesh.resource_path + m.mesh.resource_name + str(m.mesh.get_instance_id())
		if not kept.has(id): kept[id] = [_solid(m), m.mesh]          # holding the mesh keeps its number unique
		var s := MeshInstance3D.new()
		s.name = "Shade"
		s.mesh = kept[id][0]
		s.material_override = plain
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		m.add_child(s)
		if m.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:                                    # it only cast before: the light body takes its place
			m.mesh = s.mesh
			m.material_override = plain
			s.free()

## Glass and bulbs let the light through: their shader says so.
static func _casts(m: MeshInstance3D, i: int) -> bool:
	var k := m.get_active_material(i) as ShaderMaterial
	if k == null: return true
	if not kept.has(k.shader): kept[k.shader] = not k.shader.code.contains("shadows_disabled")
	return kept[k.shader]

static func _solid(m: MeshInstance3D) -> ArrayMesh:
	var v := PackedVector3Array()
	var ids := PackedInt32Array()
	var spot := {}
	for i in m.mesh.get_surface_count():
		if not _casts(m, i): continue
		var a: Array = m.mesh.surface_get_arrays(i)
		var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var to := PackedInt32Array()
		for x in p:
			if not spot.has(x):
				spot[x] = v.size()
				v.append(x)
			to.append(spot[x])
		if a[Mesh.ARRAY_INDEX] == null: ids.append_array(to)
		else:
			for n: int in a[Mesh.ARRAY_INDEX]: ids.append(to[n])
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_INDEX] = ids
	if ids.is_empty(): return null
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, all)
	im.generate_lods(60, 25, [])
	return im.get_mesh()

static func _make(meshes: Array[MeshInstance3D]) -> Dictionary:
	var out := {"off": {}, "names": {}}
	if dark == null:
		dark = ShaderMaterial.new()
		dark.shader = preload("res://shaders/man_shade.gdshader")
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	for c in Parts.ALL: all[c] = Parts.empty(c)
	for m in meshes:
		if m.skin == null or m.skin.get_bind_count() != meshes[0].skin.get_bind_count(): return {}
		var line := String(m.name).contains("_line")
		var bones := PackedStringArray()
		for i in m.skin.get_bind_count(): bones.append(m.skin.get_bind_name(i))
		var own_parts := {}                  # "Own" -> head things, "OwnGun" -> hand things
		for i in m.mesh.get_surface_count():
			var a: Array = m.mesh.surface_get_arrays(i)
			if a[Mesh.ARRAY_WEIGHTS].size() != a[Mesh.ARRAY_VERTEX].size() * 4: return {}
			a = Parts.label(a, bones, -m.skin.get_bind_pose(bones.find("head")).origin, String(m.name).begins_with("Own"))
			if m.name == "Clockman": out["rims"] = Parts.rims(a)
			if m.mesh.get_surface_count() == 1:
				var one := _body(a, line)
				if one.is_empty(): one = [a, {}]
				out[m.name] = Parts.mesh(one[0], one[1])
				out.off[m.name] = Parts.split(one[0], one[1])
			else:
				var mat: String = m.mesh.surface_get_material(i).resource_name
				var deal := Parts.deal(a[Mesh.ARRAY_INDEX], a[Mesh.ARRAY_CUSTOM0])
				for p: int in [Parts.HEAD, Parts.ARM_R]:
					if deal[p].is_empty(): continue
					var n := "Own" if p == Parts.HEAD else "OwnGun"
					var b := a.duplicate()
					b[Mesh.ARRAY_INDEX] = deal[p]
					if not own_parts.has(n): own_parts[n] = [ArrayMesh.new(), []]
					Parts.mesh(_pack(b, {}), {}, own_parts[n][0])
					own_parts[n][1].append(mat)
			if line or not _casts(m, i): continue
			var at: int = all[Mesh.ARRAY_VERTEX].size()
			for c: int in Parts.ALL:
				if c != Mesh.ARRAY_INDEX and a[c] != null: all[c].append_array(a[c])
			for n: int in a[Mesh.ARRAY_INDEX]: all[Mesh.ARRAY_INDEX].append(n + at)
		for n: String in own_parts:
			out[n] = own_parts[n][0]
			out.names[out[n].get_instance_id()] = own_parts[n][1]
	for c in [Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]: all[c] = null
	all = _weld(all)
	var few := _thin(all, SHADE)
	all[Mesh.ARRAY_INDEX] = few
	var far := {}
	far[.041] = _thin(all, .055)
	all = _pack(all, far)
	out["shade"] = Parts.mesh(all, far)
	out.off["shade"] = Parts.split(all, far)
	return out

## The arrays, and the coarser versions as index lists.
static func _body(a: Array, line: bool) -> Array:
	var welded := _weld(a)
	var lods := {}
	var was: int = a[Mesh.ARRAY_INDEX].size()
	for e in STEPS:
		var ix := _thin(welded, e)
		if ix.is_empty() or ix.size() > was * .8: continue
		was = ix.size()
		lods[e * .75] = ix if line else _seams(ix, a)
	if not line: return [a, lods]
	welded[Mesh.ARRAY_TEX_UV] = null
	welded[Mesh.ARRAY_TANGENT] = null
	return [_pack(welded, lods), lods]

## Points of one bone that share a small cube become one of them. The clothes are layered, open cloth, which the engine's
## own thinning refuses to touch; this does not care. The size of the cube is the largest possible difference.
static func _thin(a: Array, cube: float) -> PackedInt32Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var part: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var best := {}                          # cube and bone -> the point nearest to the middle of the cube
	var far := {}
	var key: Array[Vector4i] = []
	key.resize(v.size())
	for i in ix:
		var p := v[i] / cube
		var c := p.floor()
		var j := i * 4
		var bone := b[j]
		for n in range(1, 4):
			if w[j + n] > w[i * 4]:
				bone = b[j + n]
				break
		var k := Vector4i(int(c.x), int(c.y), int(c.z), bone + int(part[i * 4 + 3]) * 64)
		key[i] = k
		var d := p.distance_squared_to(c + Vector3(.5, .5, .5))
		if d < far.get(k, 9.0):
			far[k] = d
			best[k] = i
	var out := PackedInt32Array()
	var had := {}
	for i in range(0, ix.size(), 3):
		var p: int = best[key[ix[i]]]
		var q: int = best[key[ix[i + 1]]]
		var r: int = best[key[ix[i + 2]]]
		if p == q or q == r or p == r: continue
		var t := Vector3i(p, q, r) if p < q and p < r else (Vector3i(q, r, p) if q < r else Vector3i(r, p, q))
		if had.has(t): continue
		had[t] = true
		out.append(p)
		out.append(q)
		out.append(r)
	return out

## Points on the same spot (of the same part) become one.
static func _weld(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var spot := {}
	var part: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var to := PackedInt32Array()
	to.resize(v.size())
	for i in v.size():
		var k := _spot(v[i], part[i * 4 + 3])
		if not spot.has(k): spot[k] = i
		to[i] = spot[k]
	var out := a.duplicate()
	var ix := PackedInt32Array()
	var old: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for i in range(0, old.size(), 3):
		var p := to[old[i]]
		var q := to[old[i + 1]]
		var r := to[old[i + 2]]
		if p == q or q == r or p == r: continue
		ix.append(p)
		ix.append(q)
		ix.append(r)
	out[Mesh.ARRAY_INDEX] = ix
	return out

static func _spot(v: Vector3, part: float) -> Vector4i:
	var k := Vector3i(v * 5000.0)
	return Vector4i(k.x, k.y, k.z, int(part))

## Drops the points nobody uses any more; renumbers the coarser versions with them.
static func _pack(a: Array, lods: Dictionary) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var to := PackedInt32Array()
	to.resize(v.size())
	to.fill(-1)
	var keep := PackedInt32Array()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX].duplicate()
	for i in ix.size():
		var o := ix[i]
		if to[o] < 0:
			to[o] = keep.size()
			keep.append(o)
		ix[i] = to[o]
	for k: float in lods:
		var l: PackedInt32Array = lods[k].duplicate()
		for i in l.size(): l[i] = to[l[i]]
		lods[k] = l
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_INDEX] = ix
	for c: int in Parts.ALL:
		if c == Mesh.ARRAY_INDEX or a[c] == null: continue
		var from: Variant = a[c]
		var into: Variant = Parts.empty(c)
		var n: int = from.size() / v.size()
		into.resize(keep.size() * n)
		for i in keep.size():
			for j in n: into[i * n + j] = from[keep[i] * n + j]
		out[c] = into
	return out

## A coarse triangle on the welded body gets, for each corner, the picture point that lies closest to its other corners.
static func _seams(ix: PackedInt32Array, a: Array) -> PackedInt32Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var part: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var at := {}
	for i in v.size():
		var k := _spot(v[i], part[i * 4 + 3])
		if at.has(k): at[k].append(i)
		else: at[k] = PackedInt32Array([i])
	var out := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		var A: PackedInt32Array = at[_spot(v[ix[i]], part[ix[i] * 4 + 3])]
		var B: PackedInt32Array = at[_spot(v[ix[i + 1]], part[ix[i + 1] * 4 + 3])]
		var C: PackedInt32Array = at[_spot(v[ix[i + 2]], part[ix[i + 2] * 4 + 3])]
		var best := 1e9
		var p := A[0]
		var q := B[0]
		var r := C[0]
		for x in A:
			for y in B:
				var d := uv[x].distance_squared_to(uv[y])
				if d >= best: continue
				for z in C:
					var s := d + uv[y].distance_squared_to(uv[z]) + uv[z].distance_squared_to(uv[x])
					if s < best:
						best = s
						p = x
						q = y
						r = z
		out.append(p)
		out.append(q)
		out.append(r)
	return out
