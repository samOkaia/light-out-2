extends RefCounted
## Cuts a model along any plane into closed pieces, with a real cut face. Pure arithmetic on arrays, so it runs beside the game
## (Prop hands it to a worker thread); only hanging the finished pieces into the street happens in the frame itself.
## A part is one surface: {mat, line, v, n, uv, c, ix, id}. id: points on the same spot share a number, whatever their picture seams.
## Hollow things (thick > 0) get walls of that thickness and a dark inside; the others a filled face.
const DIRS: Array[Vector3] = [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, -1, 0), Vector3(0, 0, 1), Vector3(0, 0, -1),
	Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(-1, 1, 1), Vector3(-1, 1, -1), Vector3(-1, -1, 1), Vector3(-1, -1, -1),
	Vector3(1, 1, 0), Vector3(-1, 1, 0), Vector3(1, -1, 0), Vector3(-1, -1, 0), Vector3(0, 1, 1), Vector3(0, -1, 1), Vector3(0, 1, -1), Vector3(0, -1, -1), Vector3(1, 0, 1), Vector3(-1, 0, 1), Vector3(1, 0, -1), Vector3(-1, 0, -1)]

class Piece:
	var parts: Array[Dictionary] = []
	var mesh: ArrayMesh
	var line: ArrayMesh
	var hull := PackedVector3Array()       # corners of the simplified body, in model space
	var box := AABB()
	var share := 0.0                       # part of the whole weight

## Reads the surfaces of a mesh. Do this while loading: it fetches them back from the graphics card.
static func read(mesh: Mesh, line: bool, mats: Array = []) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var spot := {}
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var id := PackedInt32Array()
		id.resize(v.size())
		for i in v.size():
			var k := Vector3i((v[i] * 4000.0).round())
			if not spot.has(k): spot[k] = spot.size()
			id[i] = spot[k]
		var uv := PackedVector2Array()
		var c := PackedColorArray()
		if a[Mesh.ARRAY_TEX_UV] != null: uv = a[Mesh.ARRAY_TEX_UV]
		if a[Mesh.ARRAY_COLOR] != null: c = a[Mesh.ARRAY_COLOR]
		if uv.is_empty(): uv.resize(v.size())
		if c.is_empty():
			c.resize(v.size())
			c.fill(Color.WHITE)
		out.append({"mat": mats[s] if s < mats.size() else mesh.surface_get_material(s), "line": line, "v": v, "n": a[Mesh.ARRAY_NORMAL], "uv": uv, "c": c, "ix": a[Mesh.ARRAY_INDEX], "id": id})
	return out

## The whole job. n, D: the plane in model space. cap, inside: materials.
static func slice(parts: Array, n: Vector3, D: float, thick: float, cap: Material, inside: Material) -> Array[Piece]:
	var body: Array = []
	var shell: Array = []
	for p: Dictionary in parts:
		if p.has("lining"): continue
		(shell if p.line else body).append(p)
	var a := _split(body, n, D, thick, cap)
	var b := _split(shell, n, D, 0.0, null)
	var out: Array[Piece] = []
	for side in 2: _pieces(a[side], b[side], out, thick, inside)
	var all := 0.0
	for p in out: all += p.share
	for p in out: p.share /= maxf(all, .0001)
	return out

## Both sides of the plane: [negative, positive], each a list of parts.
static func _split(parts: Array, n: Vector3, D: float, thick: float, cap: Material) -> Array:
	var sides := [[], []]
	var pos := PackedVector3Array()          # points on the cut
	var nor := PackedVector3Array()
	var mark := {}                           # edge -> its point on the cut
	var segs := PackedInt32Array()
	var top := 0
	for p: Dictionary in parts:
		for i: int in p.id: top = maxi(top, i + 1)
	for p: Dictionary in parts:
		var v: PackedVector3Array = p.v
		var vn: PackedVector3Array = p.n
		var uv: PackedVector2Array = p.uv
		var vc: PackedColorArray = p.c
		var id: PackedInt32Array = p.id
		var ix: PackedInt32Array = p.ix
		var line: bool = p.line
		var h := PackedFloat32Array()
		h.resize(v.size())
		for i in v.size(): h[i] = n.dot(v[i]) - D
		var new_v := [PackedVector3Array(), PackedVector3Array()]
		var new_n := [PackedVector3Array(), PackedVector3Array()]
		var new_u := [PackedVector2Array(), PackedVector2Array()]
		var new_c := [PackedColorArray(), PackedColorArray()]
		var new_i := [PackedInt32Array(), PackedInt32Array()]
		var tri := [PackedInt32Array(), PackedInt32Array()]
		var to := [PackedInt32Array(), PackedInt32Array()]
		for s in 2:
			to[s].resize(v.size())
			to[s].fill(-1)
		# whole triangles first
		var cross := PackedInt32Array()
		for s in 2:
			var ti := PackedInt32Array()
			var m: PackedInt32Array = to[s]
			var keep := PackedInt32Array()
			for t in range(0, ix.size(), 3):
				var x := ix[t]
				var y := ix[t + 1]
				var z := ix[t + 2]
				var k := int(h[x] >= 0) + int(h[y] >= 0) + int(h[z] >= 0)
				if k != s * 3:
					if s == 0 and k != 3: cross.append(t)
					continue
				for q: int in [x, y, z]:
					if m[q] < 0:
						m[q] = keep.size()
						keep.append(q)
					ti.append(m[q])
			var kv := PackedVector3Array()
			var kn := PackedVector3Array()
			var ku := PackedVector2Array()
			var kc := PackedColorArray()
			var ki := PackedInt32Array()
			kv.resize(keep.size()); kn.resize(keep.size()); ku.resize(keep.size()); kc.resize(keep.size()); ki.resize(keep.size())
			for i in keep.size():
				var o := keep[i]
				kv[i] = v[o]; kn[i] = vn[o]; ku[i] = uv[o]; kc[i] = vc[o]; ki[i] = id[o]
			new_v[s] = kv; new_n[s] = kn; new_u[s] = ku; new_c[s] = kc; new_i[s] = ki
			tri[s] = ti; to[s] = m
		# then those the plane runs through: one corner on its own side, two on the other
		for t in cross:
			var x := ix[t]
			var y := ix[t + 1]
			var z := ix[t + 2]
			var sx := h[x] >= 0
			var sy := h[y] >= 0
			var sz := h[z] >= 0
			if sx == sz and sx != sy:
				var w := x
				x = y; y = z; z = w
				sx = sy
			elif sx == sy and sx != sz:
				var w := z
				z = y; y = x; x = w
				sx = sz
			var made := [0, 0]
			var f := [0.0, 0.0]
			for e in 2:
				var o := y if e == 0 else z
				var i := id[x]
				var j := id[o]
				var key := mini(i, j) * 4000000 + maxi(i, j)
				var k := h[x] / (h[x] - h[o])
				f[e] = k
				if not mark.has(key):
					mark[key] = pos.size()
					pos.append(v[x].lerp(v[o], k))
					nor.append(Vector3.ZERO)
				made[e] = mark[key]
				nor[made[e]] += vn[x].lerp(vn[o], k)
			if made[0] != made[1]: segs.append_array(PackedInt32Array([made[0], made[1]] if sx else [made[1], made[0]]))
			var alone := int(sx)
			for s in 2:
				var q := PackedInt32Array()
				for o: int in ([x] if s == alone else [y, z]):
					if to[s][o] < 0:
						to[s][o] = new_v[s].size()
						new_v[s].append(v[o]); new_n[s].append(vn[o]); new_u[s].append(uv[o]); new_c[s].append(vc[o]); new_i[s].append(id[o])
					q.append(to[s][o])
				for e in 2:
					var o := y if e == 0 else z
					var nn := vn[x].lerp(vn[o], f[e])
					if line: nn = (nn + (n if s == 0 else -n)).normalized()      # the ink rolls round the edge
					q.append(new_v[s].size())
					new_v[s].append(pos[made[e]]); new_n[s].append(nn); new_u[s].append(uv[x].lerp(uv[o], f[e])); new_c[s].append(vc[x].lerp(vc[o], f[e])); new_i[s].append(top + made[e])
				if s == alone: tri[s].append_array(PackedInt32Array([q[0], q[1], q[2]]))
				else: tri[s].append_array(PackedInt32Array([q[0], q[1], q[3], q[0], q[3], q[2]]))
		for s in 2:
			if tri[s].size() > 0:
				var np := {"mat": p.mat, "line": line, "v": new_v[s], "n": new_n[s], "uv": new_u[s], "c": new_c[s], "ix": tri[s], "id": new_i[s]}
				if p.has("cap"): np.cap = true
				sides[s].append(np)
	if cap != null and segs.size() > 0: _face(sides, pos, nor, segs, n, thick, cap, top)
	return sides

## The cut face: finds the closed lines on the plane and fills them, or gives them walls.
static func _face(sides: Array, pos: PackedVector3Array, nor: PackedVector3Array, segs: PackedInt32Array, n: Vector3, thick: float, cap: Material, top: int) -> void:
	var U := n.cross(Vector3.UP if absf(n.y) < .8 else Vector3.RIGHT).normalized()
	var V := n.cross(U)
	var flat := PackedVector2Array()
	for q in pos: flat.append(Vector2(U.dot(q), V.dot(q)))
	var at := {}
	for i in range(0, segs.size(), 2):
		for e in 2:
			var k := segs[i + e]
			if at.has(k): at[k].append(i)
			else: at[k] = [i]
	var used := PackedByteArray()
	used.resize(segs.size())
	var loops: Array[PackedInt32Array] = []
	var closed: Array[bool] = []
	for s0 in range(0, segs.size(), 2):
		if used[s0]: continue
		used[s0] = 1
		var chain: Array[int] = [segs[s0], segs[s0 + 1]]
		var ring := false
		for way in 2:
			while true:
				var end: int = chain[-1]
				var nx := -1
				for i: int in at[end]:
					if not used[i]:
						nx = i
						break
				if nx < 0: break
				used[nx] = 1
				var o := segs[nx] if segs[nx + 1] == end else segs[nx + 1]
				if o == chain[0]:
					ring = true
					break
				chain.append(o)
			if ring: break
			chain.reverse()
		loops.append(PackedInt32Array(chain))
		closed.append(ring)
	# loose ends that nearly meet belong together
	var i := 0
	while i < loops.size():
		if closed[i]:
			i += 1
			continue
		var best := -1
		var near := .03
		var flip := 0
		for j in loops.size():
			if j == i or closed[j]: continue
			var e := pos[loops[i][-1]]
			for w in 2:
				var d := e.distance_to(pos[loops[j][-w]])
				if d < near: near = d; best = j; flip = w
		if best < 0:
			i += 1
			continue
		var o: PackedInt32Array = loops[best]
		if flip == 1: o.reverse()
		var both := loops[i].duplicate()
		both.append_array(o)
		loops[i] = both
		loops.remove_at(best)
		closed.remove_at(best)
		i = 0
	var fv := PackedVector2Array()
	var fk := PackedInt32Array()              # number of the point on the cut, or -1 for the inner edge
	var fa := PackedFloat32Array()
	var fi := PackedInt32Array()
	for l in loops.size():
		var L := loops[l]
		var m := L.size()
		var poly := PackedVector2Array()
		for k in L: poly.append(flat[k])
		var long := 0.0
		for k in m - 1: long += poly[k].distance_to(poly[k + 1])
		if long < .015: continue
		var gap := poly[0].distance_to(poly[m - 1])
		var ring := m > 2 and (closed[l] or gap < long * .35)
		var area := 0.0
		for k in m: area += poly[k].cross(poly[(k + 1) % m]) * .5
		if ring and absf(area) < .00002: continue
		# which side is outside? the surface's own normals say it
		var out := 0.0
		for k in (m if ring else m - 1):
			var e := poly[(k + 1) % m] - poly[k]
			var nn := nor[L[k]]
			out += Vector2(e.y, -e.x).dot(Vector2(U.dot(nn), V.dot(nn)))
		var sg := 1.0 if out >= 0 else -1.0
		var hole := ring and sg * area < 0
		var base := fv.size()
		var full := ring and not hole and (thick <= 0 or absf(area) < long * thick * 1.2)
		if full:
			var ti := Geometry2D.triangulate_polygon(poly)
			if ti.is_empty():                         # lines that cross themselves: fill the outer shape instead
				poly = Geometry2D.convex_hull(poly)
				ti = Geometry2D.triangulate_polygon(poly)
				for q in poly: fv.append(q); fk.append(-1); fa.append(.9)
			else:
				for k in m: fv.append(poly[k]); fk.append(L[k]); fa.append(.95)
			for k in range(0, ti.size(), 3):
				var A := poly[ti[k]]
				var turn := (poly[ti[k + 1]] - A).cross(poly[ti[k + 2]] - A) > 0
				fi.append_array(PackedInt32Array([base + ti[k], base + ti[k + 1], base + ti[k + 2]] if turn else [base + ti[k], base + ti[k + 2], base + ti[k + 1]]))
			continue
		var w := thick if thick > 0 else .02
		for k in m:
			var p0 := poly[(k - 1 + m) % m] if ring or k > 0 else poly[k]
			var p1 := poly[(k + 1) % m] if ring or k < m - 1 else poly[k]
			var e0 := (poly[k] - p0).normalized()
			var e1 := (p1 - poly[k]).normalized()
			var side := Vector2(e0.y + e1.y, -e0.x - e1.x).normalized() * sg
			var q := maxf(.5, side.dot(Vector2(e1.y, -e1.x) * sg if e1 != Vector2.ZERO else side))
			fv.append(poly[k]); fk.append(L[k]); fa.append(1.0)
			fv.append(poly[k] - side * w / q); fk.append(-1); fa.append(.55)
		for k in (m if ring else m - 1):
			var a := base + k * 2
			var b := base + ((k + 1) % m) * 2
			for t: Array in [[a, b, b + 1], [a, b + 1, a + 1]]:
				var turn: bool = (fv[t[1]] - fv[t[0]]).cross(fv[t[2]] - fv[t[0]]) > 0
				fi.append_array(PackedInt32Array(t if turn else [t[0], t[2], t[1]]))
	if fi.is_empty(): return
	var D := n.dot(pos[0])
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var id := PackedInt32Array()
	var last := 0
	for k in fv.size():
		if fk[k] >= 0: last = fk[k]
		v.append(pos[fk[k]] if fk[k] >= 0 else U * fv[k].x + V * fv[k].y + n * D)
		uv.append(fv[k])
		c.append(Color(fa[k], fa[k], fa[k]))
		id.append(top + (fk[k] if fk[k] >= 0 else last))      # the inner edge belongs to the wall beside it
	for s in 2:                                              # U x V = n: counter-clockwise seen from +n, and Godot wants clockwise
		var ix := fi.duplicate()
		if s == 0:
			for k in range(0, ix.size(), 3):
				var o := ix[k + 1]
				ix[k + 1] = ix[k + 2]
				ix[k + 2] = o
		var nn := PackedVector3Array()
		nn.resize(v.size())
		nn.fill(n if s == 0 else -n)
		sides[s].append({"mat": cap, "line": false, "v": v, "n": nn, "uv": uv, "c": c, "ix": ix, "id": id, "cap": true})

static func _root(up: PackedInt32Array, i: int) -> int:
	while up[i] != i:
		up[i] = up[up[i]]
		i = up[i]
	return i

## One side of the cut can be several things (the legs of a bench): each gets its own body.
static func _pieces(body: Array, shell: Array, out: Array[Piece], thick: float, inside: Material) -> void:
	if body.is_empty(): return
	var top := 0
	for p: Dictionary in body:
		for i: int in p.id: top = maxi(top, i + 1)
	var up := PackedInt32Array()
	up.resize(top)
	for i in top: up[i] = i
	for p: Dictionary in body:
		var id: PackedInt32Array = p.id
		var ix: PackedInt32Array = p.ix
		for t in range(0, ix.size(), 3):
			var a := id[ix[t]]
			while up[a] != a: a = up[a]
			var b := id[ix[t + 1]]
			while up[b] != b: b = up[b]
			var c := id[ix[t + 2]]
			while up[c] != c: c = up[c]
			if b < a: up[a] = b; a = b
			elif a < b: up[b] = a
			if c < a: up[a] = c
			elif a < c: up[c] = a
	var box := {}
	for p: Dictionary in body:
		var v: PackedVector3Array = p.v
		var id: PackedInt32Array = p.id
		for i in v.size():
			var r := _root(up, id[i])
			if box.has(r): box[r] = box[r].expand(v[i])
			else: box[r] = AABB(v[i], Vector3.ZERO)
	# what touches or nearly touches is one thing; crumbs go with their nearest neighbour
	var big: Array[AABB] = []
	var who: Array = []
	var crumbs: Array = []
	var whole := 0.0
	for r: int in box: whole = maxf(whole, box[r].size.length())
	for r: int in box:
		if box[r].size.length() < maxf(.10, whole * .16): crumbs.append(r)
		else:
			big.append(box[r])
			who.append([r])
	if big.is_empty(): return
	var again := true
	while again:
		again = false
		for i in range(big.size() - 1, 0, -1):
			for j in i:
				if big[i].grow(.018).intersects(big[j]):
					big[j] = big[j].merge(big[i])
					who[j].append_array(who[i])
					big.remove_at(i)
					who.remove_at(i)
					again = true
					break
	var home := {}
	for g in who.size():
		for r: int in who[g]: home[r] = g
	for r: int in crumbs:
		var best := 0
		var near := 1e9
		for g in big.size():
			var m: Vector3 = box[r].get_center()
			var d := m.distance_squared_to(m.clamp(big[g].position, big[g].end))
			if d < near: near = d; best = g
		home[r] = best
		big[best] = big[best].merge(box[r])
	var made: Array[Piece] = []
	for g in big.size(): made.append(Piece.new())
	if made.size() == 1:
		for p: Dictionary in body: made[0].parts.append(p)
		for p: Dictionary in shell: made[0].parts.append(p)
	else:
		for p: Dictionary in body:
			var g := PackedInt32Array()
			g.resize(p.v.size())
			for i in g.size(): g[i] = home[_root(up, p.id[i])]
			_share(p, g, made)
		for p: Dictionary in shell:                  # the ink follows the thing it lies on
			var g := PackedInt32Array()
			g.resize(p.v.size())
			for i in g.size():
				var near := 1e9
				for k in big.size():
					var d: float = p.v[i].distance_squared_to(p.v[i].clamp(big[k].position, big[k].end))
					if d < near: near = d; g[i] = k
			_share(p, g, made)
	for g in made.size():
		var m := made[g]
		m.box = big[g]
		_finish(m, thick, inside)
		out.append(m)

static func _share(p: Dictionary, g: PackedInt32Array, made: Array[Piece]) -> void:
	var ix: PackedInt32Array = p.ix
	for k in made.size():
		var to := {}
		var q := p.duplicate()
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var c := PackedColorArray()
		var id := PackedInt32Array()
		var ti := PackedInt32Array()
		for t in range(0, ix.size(), 3):
			if g[ix[t]] != k: continue
			for e in 3:
				var o := ix[t + e]
				if not to.has(o):
					to[o] = v.size()
					v.append(p.v[o]); n.append(p.n[o]); uv.append(p.uv[o]); c.append(p.c[o]); id.append(p.id[o])
				ti.append(to[o])
		if ti.is_empty(): continue
		q.v = v; q.n = n; q.uv = uv; q.c = c; q.id = id; q.ix = ti
		made[k].parts.append(q)

## Meshes, simplified body and weight of one piece.
static func _finish(m: Piece, thick: float, inside: Material) -> void:
	var pts := PackedVector3Array()
	for p in m.parts:
		if p.line: continue
		var v: PackedVector3Array = p.v
		var step := maxi(1, v.size() / 260)
		for i in range(0, v.size(), step): pts.append(v[i])
	var ends := {}
	for d in DIRS:
		var best := -1e9
		var at := 0
		for i in pts.size():
			var k := d.dot(pts[i])
			if k > best: best = k; at = i
		ends[at] = true
	for i: int in ends: m.hull.append(pts[i])
	var s := m.box.size
	m.share = maxf(s.x, .02) * maxf(s.y, .02) * maxf(s.z, .02)
	if thick > 0: _line_inside(m, thick, inside)
	m.mesh = _mesh(m.parts, false)
	m.line = _mesh(m.parts, true)

## Hollow things: the same walls once more, turned round and a wall's thickness further in.
static func _line_inside(m: Piece, thick: float, mat: Material) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	for p in m.parts:
		if p.line or p.has("cap"): continue
		var base := v.size()
		var pv: PackedVector3Array = p.v
		var pn: PackedVector3Array = p.n
		for i in pv.size():
			v.append(pv[i] - pn[i] * thick)
			n.append(-pn[i])
			c.append(Color(.34, .34, .34))
		uv.append_array(p.uv)
		var pi: PackedInt32Array = p.ix
		for t in range(0, pi.size(), 3): ix.append_array(PackedInt32Array([base + pi[t], base + pi[t + 2], base + pi[t + 1]]))
	if ix.size() > 0: m.parts.append({"mat": mat, "line": false, "lining": true, "v": v, "n": n, "uv": uv, "c": c, "ix": ix, "id": PackedInt32Array()})

static func _mesh(parts: Array[Dictionary], line: bool) -> ArrayMesh:
	var by := {}                                  # one draw per material
	for p in parts:
		if p.line != line: continue
		if not by.has(p.mat): by[p.mat] = []
		by[p.mat].append(p)
	if by.is_empty(): return null
	var out := ArrayMesh.new()
	for mat: Material in by:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var uv := PackedVector2Array()
		var c := PackedColorArray()
		var ix := PackedInt32Array()
		for p: Dictionary in by[mat]:
			var base := v.size()
			v.append_array(p.v); n.append_array(p.n)
			if not line: uv.append_array(p.uv); c.append_array(p.c)
			if base == 0: ix.append_array(p.ix)
			else:
				for i: int in p.ix: ix.append(i + base)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_INDEX] = ix
		if not line: a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_COLOR] = c
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mat)
	return out
