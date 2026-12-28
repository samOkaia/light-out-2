class_name Lean
## Makes a man cheap to draw without a visible difference, once per model while loading.
## The scanned bodies arrive with every picture seam cut open, so the importer cannot thin them for the distance. Here:
## - body: the same mesh, plus coarser versions the engine takes when the difference is under a pixel
## - outline shell: seams welded (a quarter of the points to move) plus the same coarser versions
## - shadow: one light closed body for all shadow pictures, instead of every buckle in every one of them
const STEPS: Array[float] = [.013, .024, .045, .08]      # metres: size of the cubes that become one point
const SHADE := .028
static var kept := {}                      # model file -> {mesh name: mesh, "shade": mesh}
static var plain: StandardMaterial3D

static func dress(model: Node3D, file: String, meshes: Array[MeshInstance3D]) -> void:
	if not kept.has(file): kept[file] = _make(meshes)
	var k: Dictionary = kept[file]
	for m in meshes:
		if k.has(m.name): m.mesh = k[m.name]
	if not k.has("shade"): return
	var src := meshes[0]
	var s := MeshInstance3D.new()
	s.name = "Shade"
	s.mesh = k.shade
	s.skin = src.skin
	s.material_override = plain
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	src.get_parent().add_child(s)
	s.transform = src.transform
	s.skeleton = src.skeleton
	for m in meshes: m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	meshes.append(s)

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
	var out := {}
	if plain == null: plain = StandardMaterial3D.new()
	var v := PackedVector3Array()
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	var ids := PackedInt32Array()
	for m in meshes:
		if m.skin == null or m.skin.get_bind_count() != meshes[0].skin.get_bind_count(): return {}
		var line := String(m.name).contains("_line")
		if m.mesh.get_surface_count() == 1:
			var a: Array = m.mesh.surface_get_arrays(0)
			var one := _body(a, line)
			if one: out[m.name] = one
		if line: continue
		for i in m.mesh.get_surface_count():
			if not _casts(m, i): continue
			var a: Array = m.mesh.surface_get_arrays(i)
			if a[Mesh.ARRAY_WEIGHTS].size() != a[Mesh.ARRAY_VERTEX].size() * 4: return {}
			var at := v.size()
			v.append_array(a[Mesh.ARRAY_VERTEX])
			b.append_array(a[Mesh.ARRAY_BONES])
			w.append_array(a[Mesh.ARRAY_WEIGHTS])
			for n: int in a[Mesh.ARRAY_INDEX]: ids.append(n + at)
	var all := []
	all.resize(Mesh.ARRAY_MAX)
	all[Mesh.ARRAY_VERTEX] = v
	all[Mesh.ARRAY_BONES] = b
	all[Mesh.ARRAY_WEIGHTS] = w
	all[Mesh.ARRAY_INDEX] = ids
	all = _weld(all)
	var few := _thin(all, SHADE)
	all[Mesh.ARRAY_INDEX] = few
	var far := {}
	far[.041] = _thin(all, .055)
	var sh := ArrayMesh.new()
	sh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pack(all, far), [], far)
	out["shade"] = sh
	return out

static func _body(a: Array, line: bool) -> ArrayMesh:
	var welded := _weld(a)
	var lods := {}
	var was: int = a[Mesh.ARRAY_INDEX].size()
	for e in STEPS:
		var ix := _thin(welded, e)
		if ix.is_empty() or ix.size() > was * .8: continue
		was = ix.size()
		lods[e * .75] = ix if line else _seams(ix, a)
	if lods.is_empty(): return null
	var m := ArrayMesh.new()
	if line:
		welded[Mesh.ARRAY_TEX_UV] = null
		welded[Mesh.ARRAY_TANGENT] = null
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pack(welded, lods), [], lods)
	else: m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods)
	return m

## Points of one bone that share a small cube become one of them. The clothes are layered, open cloth, which the engine's
## own thinning refuses to touch; this does not care. The size of the cube is the largest possible difference.
static func _thin(a: Array, cube: float) -> PackedInt32Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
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
		var k := Vector4i(int(c.x), int(c.y), int(c.z), bone)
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

## Points on the same spot become one.
static func _weld(a: Array) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var spot := {}
	var to := PackedInt32Array()
	to.resize(v.size())
	for i in v.size():
		var k := Vector3i(v[i] * 5000.0)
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
	for c in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		if a[c] == null: continue
		var n := PackedVector3Array()
		for o in keep: n.append(a[c][o])
		out[c] = n
	var b := PackedInt32Array()
	var w := PackedFloat32Array()
	for o in keep:
		for j in 4:
			b.append(a[Mesh.ARRAY_BONES][o * 4 + j])
			w.append(a[Mesh.ARRAY_WEIGHTS][o * 4 + j])
	out[Mesh.ARRAY_BONES] = b
	out[Mesh.ARRAY_WEIGHTS] = w
	return out

## A coarse triangle on the welded body gets, for each corner, the picture point that lies closest to its other corners.
static func _seams(ix: PackedInt32Array, a: Array) -> PackedInt32Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var at := {}
	for i in v.size():
		var k := Vector3i(v[i] * 5000.0)
		if at.has(k): at[k].append(i)
		else: at[k] = PackedInt32Array([i])
	var out := PackedInt32Array()
	for i in range(0, ix.size(), 3):
		var A: PackedInt32Array = at[Vector3i(v[ix[i]] * 5000.0)]
		var B: PackedInt32Array = at[Vector3i(v[ix[i + 1]] * 5000.0)]
		var C: PackedInt32Array = at[Vector3i(v[ix[i + 2]] * 5000.0)]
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
