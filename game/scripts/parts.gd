class_name Parts
## Where a man can come apart. Worked out once per model while loading, so a cut itself costs almost nothing:
## - every triangle belongs to one of seven parts; the number rides along in CUSTOM0.w, the resting place in CUSTOM0.xyz,
##   and the shader leaves a part out when its bit in "gone" is set
## - the same parts as meshes of their own, for what falls off
## - torn ends (assets/gore/gore.glb), fitted to the real hole of this man and moving with his bones
const HEAD := 0
const CHEST := 1
const ARM_L := 2
const ARM_R := 3
const HIPS := 4
const LEG_L := 5
const LEG_R := 6
const ALL := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TANGENT, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]
const OF := {"head": 0, "chest": 1, "spine": 1, "armL": 2, "foreL": 2, "handL": 2, "armR": 3, "foreR": 3, "handR": 3, "hips": 4, "thighL": 5, "shinL": 5, "footL": 5, "thighR": 6, "shinR": 6, "footR": 6}
# cut: [torn end, parts that come off, the bone they hang on, bones with weight that go with them, direction out of the trunk, the two parts at the edge]
const CUTS := {
	"head": ["Neck", [0], "head", ["head"], Vector3.UP, [[0], [1]]],
	"armL": ["Shoulder", [2], "armL", ["armL", "foreL"], Vector3.LEFT, [[2], [1]]],
	"armR": ["Shoulder", [3], "armR", ["armR", "foreR"], Vector3.RIGHT, [[3], [1]]],
	"legL": ["Hip", [5], "thighL", ["thighL", "shinL"], Vector3(-.25, -1, 0), [[5], [4]]],
	"legR": ["Hip", [6], "thighR", ["thighR", "shinR"], Vector3(.25, -1, 0), [[6], [4]]],
	"waist": ["Waist", [4, 5, 6], "hips", ["hips", "thighL", "shinL", "thighR", "shinR"], Vector3.DOWN, [[4], [1]]]}
const BINS := 32

static func bits(cut: String) -> int:
	var b := 0
	for p: int in CUTS[cut][1]: b |= 1 << p
	return b

static func empty(c: int) -> Variant:
	match c:
		Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL: return PackedVector3Array()
		Mesh.ARRAY_COLOR: return PackedColorArray()
		Mesh.ARRAY_TEX_UV: return PackedVector2Array()
		Mesh.ARRAY_BONES, Mesh.ARRAY_INDEX: return PackedInt32Array()
	return PackedFloat32Array()

static func mesh(a: Array, lods: Dictionary, into: ArrayMesh = null) -> ArrayMesh:
	var m := into if into else ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return m

## Gives every triangle its part; points on a border are doubled, so no triangle belongs to two.
static func label(a: Array, bones: PackedStringArray, neck: Vector3, hard := false) -> Array:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX].duplicate()
	var of := PackedInt32Array()
	for n in bones: of.append(OF[n])
	var sum := PackedFloat32Array()            # seven shares per point
	sum.resize(v.size() * 7)
	for i in v.size() * 4: sum[(i >> 2) * 7 + of[b[i]]] += w[i]
	var mine := PackedInt32Array()
	mine.resize(v.size())
	mine.fill(-1)
	var twin := {}
	var from := PackedInt32Array()
	for i in v.size(): from.append(i)
	for t in range(0, ix.size(), 3):
		var best := 0
		var most := -1.0
		for p in 7:
			var s := sum[ix[t] * 7 + p] + sum[ix[t + 1] * 7 + p] + sum[ix[t + 2] * 7 + p]
			if s > most:
				most = s
				best = p
		if best == HEAD and not hard:                       # hoods and hoses reach down to the shoulders: the neck is where he parts
			var c := (v[ix[t]] + v[ix[t + 1]] + v[ix[t + 2]]) / 3
			if c.y < neck.y - .025 or Vector2(c.x - neck.x, c.z - neck.z).length() > lerpf(.125, .24, clampf((c.y - neck.y) / .10, 0, 1)): best = CHEST
		for j in 3:
			var o := ix[t + j]
			if mine[o] < 0: mine[o] = best
			elif mine[o] != best:
				var k := o * 8 + best
				if not twin.has(k):
					twin[k] = from.size()
					from.append(o)
					mine.append(best)
				ix[t + j] = twin[k]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for c: int in ALL:
		if c == Mesh.ARRAY_INDEX or a[c] == null: continue
		var src: Variant = a[c]
		var n: int = src.size() / v.size()
		var x: Variant = src.duplicate()
		for i in range(v.size(), from.size()):
			for j in n: x.append(src[from[i] * n + j])
		out[c] = x
	var cu := PackedFloat32Array()
	cu.resize(from.size() * 4)
	for i in from.size():
		var p := v[from[i]]
		cu[i * 4] = p.x
		cu[i * 4 + 1] = p.y
		cu[i * 4 + 2] = p.z
		cu[i * 4 + 3] = maxi(mine[i], 0)
	out[Mesh.ARRAY_CUSTOM0] = cu
	out[Mesh.ARRAY_INDEX] = ix
	return out

## Index list -> seven lists, one per part.
static func deal(ix: PackedInt32Array, cu: PackedFloat32Array) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []
	for p in 7: out.append(PackedInt32Array())
	for t in range(0, ix.size(), 3):
		var o := out[int(cu[ix[t] * 4 + 3])]
		o.append(ix[t])
		o.append(ix[t + 1])
		o.append(ix[t + 2])
		out[int(cu[ix[t] * 4 + 3])] = o
	return out

## What can fall off, as meshes: cut -> mesh.
static func split(a: Array, lods: Dictionary) -> Dictionary:
	var cu: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var fine := deal(a[Mesh.ARRAY_INDEX], cu)
	var far := {}
	for k: float in lods: far[k] = deal(lods[k], cu)
	var out := {}
	for c: String in CUTS:
		var b := a.duplicate()
		var ix := PackedInt32Array()
		for p: int in CUTS[c][1]: ix.append_array(fine[p])
		if ix.is_empty(): continue
		b[Mesh.ARRAY_INDEX] = ix
		var l := {}
		for k: float in far:
			var q := PackedInt32Array()
			for p: int in CUTS[c][1]: q.append_array(far[k][p])
			if not q.is_empty(): l[k] = q
		b = Lean._pack(b, l)
		out[c] = mesh(b, l)
	return out

## The edge of every cut on the resting body: middle, axes, and per direction how far it reaches and how high it lies.
static func rims(a: Array) -> Dictionary:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var cu: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var b: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var w: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var here := {}
	for i in v.size():
		var k := Vector3i(v[i] * 5000.0)
		here[k] = here.get(k, 0) | (1 << int(cu[i * 4 + 3]))
	var out := {}
	for c: String in CUTS:
		var e: Array = CUTS[c][5]
		var p := PackedInt32Array()
		var done := {}
		for i in v.size():
			var k := Vector3i(v[i] * 5000.0)
			var h: int = here[k]
			if not done.has(k) and h & (1 << e[0][0]) and h & (1 << e[1][0]):
				done[k] = true
				p.append(i)
		if p.size() < 8: continue
		var o := Vector3.ZERO
		for i in p: o += v[i] / p.size()
		var n: Vector3 = CUTS[c][4].normalized()
		var Z := (Vector3.BACK - n * n.dot(Vector3.BACK)).normalized()
		var B := Basis(n.cross(Z), n, Z)
		# the middle is the middle of the outline, not of the points
		var lo := Vector2(9, 9)
		var hi := -lo
		for i in p:
			var q := B.inverse() * (v[i] - o)
			lo = lo.min(Vector2(q.x, q.z))
			hi = hi.max(Vector2(q.x, q.z))
		o += B * Vector3((lo.x + hi.x) * .5, 0, (lo.y + hi.y) * .5)
		var r := PackedFloat32Array()
		var y := PackedFloat32Array()
		r.resize(BINS)
		y.resize(BINS)
		for i in p:
			var q := B.inverse() * (v[i] - o)
			var k := int(fposmod(atan2(q.z, q.x) / TAU, 1.0) * BINS) % BINS
			var l := Vector2(q.x, q.z).length()
			if l > r[k]:
				r[k] = l
				y[k] = q.y
		for pass_ in BINS:
			for k in BINS:
				if r[k] > 0: continue
				var f := (k + 1) % BINS
				var g := (k + BINS - 1) % BINS
				if r[f] > 0 and r[g] > 0:
					r[k] = (r[f] + r[g]) * .5
					y[k] = (y[f] + y[g]) * .5
				elif r[f] > 0 or r[g] > 0:
					r[k] = maxf(r[f], r[g])
					y[k] = y[f] if r[f] > 0 else y[g]
		var r2 := r.duplicate()
		var y2 := y.duplicate()
		var mean := 0.0
		for k in BINS:
			var f := (k + 1) % BINS
			var g := (k + BINS - 1) % BINS
			r2[k] = maxf(r[k] * .6 + (r[f] + r[g]) * .2, r[k] * .97)
			y2[k] = y[k] * .5 + (y[f] + y[g]) * .25
			mean += r2[k] / BINS
		# the skin of the edge: the points themselves, and their average for the inside
		var sum := {}
		var tot := 0.0
		for i in p:
			for j in 4:
				sum[b[i * 4 + j]] = sum.get(b[i * 4 + j], 0.0) + w[i * 4 + j]
				tot += w[i * 4 + j]
		var top: Array = sum.keys()
		top.sort_custom(func(l: int, m: int) -> bool: return sum[l] > sum[m])
		var ab := PackedInt32Array([0, 0, 0, 0])
		var aw := PackedFloat32Array([0, 0, 0, 0])
		var got := 0.0
		for j in mini(4, top.size()):
			ab[j] = top[j]
			aw[j] = sum[top[j]]
			got += aw[j]
		for j in 4: aw[j] /= got
		var pts := PackedVector3Array()
		var pb := PackedInt32Array()
		var pw := PackedFloat32Array()
		for i in p:
			pts.append(v[i])
			for j in 4:
				pb.append(b[i * 4 + j])
				pw.append(w[i * 4 + j])
		out[c] = {"o": o, "B": B, "r": r2, "y": y2, "R": mean, "bones": ab, "weights": aw, "pts": pts, "pb": pb, "pw": pw}
	return out

## Fits the torn ends to the holes. kept.caps: cut + "A" (stays on the man) or "B" (on what came off).
static func caps(k: Dictionary) -> void:
	k["caps"] = {}
	if not k.has("rims"): return
	var f := "res://assets/gore/gore.glb"
	if not ResourceLoader.exists(f): return
	var art: Node = load(f).instantiate()
	for c: String in k.rims:
		for side: String in ["A", "B"]:
			var src := art.find_child(CUTS[c][0] + side, true, false) as MeshInstance3D
			k.caps[c + side] = _fit(src.mesh.surface_get_arrays(0), k.rims[c], side == "B")
	art.free()

static func _fit(a: Array, rim: Dictionary, flip: bool) -> ArrayMesh:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX].duplicate()
	var nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL].duplicate()
	var B: Basis = rim.B
	var r: PackedFloat32Array = rim.r
	var y: PackedFloat32Array = rim.y
	var pts: PackedVector3Array = rim.pts
	var tall: float = minf(rim.R, .17)          # wide holes do not make taller flesh
	var bo := PackedInt32Array()
	var we := PackedFloat32Array()
	bo.resize(v.size() * 4)
	we.resize(v.size() * 4)
	var up := -1.0 if flip else 1.0
	for i in v.size():
		var q := v[i]
		var d := Vector2(-q.x if flip else q.x, q.z)
		var l := d.length()
		var t := fposmod(atan2(d.y, d.x) / TAU, 1.0) * BINS - .5
		var e := posmod(floori(t), BINS)
		var g := (e + 1) % BINS
		var m := t - floorf(t)
		var R := lerpf(r[e], r[g], m)
		var h := lerpf(y[e], y[g], m) * minf(l, 1.0) * minf(l, 1.0)
		if l > 0: d = d / l * (R * minf(l, 1.0) * 1.004 + maxf(l - 1, 0) * tall)
		v[i] = rim.o + B * Vector3(d.x, h + (q.y * tall - .004) * up, d.y)
		nn[i] = (B * Vector3(-nn[i].x if flip else nn[i].x, nn[i].y * up, nn[i].z)).normalized()
		var near := -1
		if l > .78 and q.y < .5:
			var far := 1e9
			for j in pts.size():
				var x := pts[j].distance_squared_to(v[i])
				if x < far:
					far = x
					near = j
		for j in 4:
			bo[i * 4 + j] = rim.pb[near * 4 + j] if near >= 0 else rim.bones[j]
			we[i * 4 + j] = rim.pw[near * 4 + j] if near >= 0 else rim.weights[j]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = nn
	out[Mesh.ARRAY_COLOR] = a[Mesh.ARRAY_COLOR]
	out[Mesh.ARRAY_TEX_UV] = a[Mesh.ARRAY_TEX_UV]
	out[Mesh.ARRAY_BONES] = bo
	out[Mesh.ARRAY_WEIGHTS] = we
	out[Mesh.ARRAY_INDEX] = a[Mesh.ARRAY_INDEX]
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, out)
	im.generate_lods(60, 25, [])
	return im.get_mesh()
