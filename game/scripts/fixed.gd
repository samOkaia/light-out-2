extends Node3D
## Things that stand fast but answer: a stall falls apart, the covered car dents and rocks, a hydrant sprays, a shop window breaks,
## an awning comes down, iron only gets scarred. dress.gd makes them and asks each of them whether a blow reached it.
const Slicer := preload("res://scripts/slicer.gd")
var kind := ""
var dress: Dress
var box := AABB()                          # in its own space: what can be hit
var solid: StaticBody3D
var busy := false
var parts: Array = []
var meshes: Array[MeshInstance3D] = []     # what is drawn (body, ink)
var src: Array = []                        # names in the street model
var rock := Vector2.ZERO                   # the car on its springs: angle and speed
var slide := Vector3.ZERO
var moved := 0.0
var spray: GPUParticles3D
var spray_t := 0.0
var noise: AudioStreamPlayer3D
var cd := 0.0
var more := []

func _init() -> void: set_process(false)

func block(size: Vector3, at: Vector3, round_ := false) -> void:
	solid = StaticBody3D.new()
	var c := CollisionShape3D.new()
	if round_:
		c.shape = CylinderShape3D.new()
		c.shape.radius = size.x * .5
		c.shape.height = size.y
	else:
		c.shape = BoxShape3D.new()
		c.shape.size = size
	solid.position = at
	solid.add_child(c)
	solid.set_meta("fixed", self)
	add_child(solid)

## The stall: a counter to lie on, four posts, a roof.
func stand() -> void:
	block(Vector3(2.6, .89, 1.3), Vector3(0, .445, 0))
	for q: Array in [[Vector3(2.7, .22, 1.5), Vector3(0, 2.16, 0)], [Vector3(.08, 1.3, .08), Vector3(-1.15, 1.5, -.55)], [Vector3(.08, 1.3, .08), Vector3(1.15, 1.5, -.55)], [Vector3(.08, 1.3, .08), Vector3(-1.15, 1.5, .55)], [Vector3(.08, 1.3, .08), Vector3(1.15, 1.5, .55)]]:
		var c := CollisionShape3D.new()
		c.shape = BoxShape3D.new()
		c.shape.size = q[0]
		c.position = q[1] - solid.position
		solid.add_child(c)

## How far a point is from it.
func gap(at: Vector3) -> float:
	var l := global_transform.affine_inverse() * at
	return l.distance_to(l.clamp(box.position, box.end))

func nearest(at: Vector3) -> Vector3:
	var l := global_transform.affine_inverse() * at
	return global_transform * l.clamp(box.position, box.end)

# ---------------------------------------------------------------- a blow of the Fan
func slash(at: Vector3, n: Vector3, dir: Vector3) -> String:
	match kind:
		"Window":
			_break(at, dir)
			return "glass"
		"Stall":
			_fell(at, n, dir)
			return "wood"
		"Awning":
			_drop(at, n, dir)
			return "cloth"
		"Car":
			_mark(at, n, "cloth", 1.1)
			_dent(nearest(at), dir * .6)
			rock.y += .5 * signf(dir.dot(global_basis.x))
			set_process(true)
			Fx.play("rip", at, -3)
			Fx.burst(nearest(at), -dir, 8, Color("5a6470"), 2.5, 1.0, .7)
			return "cloth"
	var p := _mark(at, n, "metal", .32 if kind == "Hydrant" else .5)
	Fx.play("clang", p, -4)
	Fx.burst(p, -dir, 16, Color("ffd890"), 6, .4, .4)
	if kind == "Hydrant": _burst()
	return "iron"

## Finds the skin of the thing where the blade met it and leaves its line there.
func _mark(at: Vector3, n: Vector3, look: String, long: float) -> Vector3:
	var eye := at
	if get_viewport().get_camera_3d(): eye = get_viewport().get_camera_3d().global_position
	var c := global_transform * box.get_center()
	c.y = clampf(at.y, global_position.y + box.position.y, global_position.y + box.end.y)
	var p := nearest(at)
	var out := (eye - c)
	out.y = 0
	if kind == "Car":                       # its long side or its nose
		var l := global_basis.inverse() * (eye - global_transform * box.get_center())
		out = global_basis.x * signf(l.x) if absf(l.x) > box.size.x * .5 else global_basis.z * signf(l.z)
		var q := global_transform.affine_inverse() * p
		if absf(l.x) > box.size.x * .5: q.x = box.size.x * .42 * signf(l.x)
		else: q.z = box.end.z * signf(l.z) * .94
		p = global_transform * q
	out = out.normalized()
	Dress.scar(p, out, n.cross(out), long, look, 1.0 if kind == "Car" else .5)
	return p

# ---------------------------------------------------------------- something heavy flew into it
func struck(at: Vector3, v: Vector3, weight: float) -> void:
	if cd > dress.game.time: return
	cd = dress.game.time + .25
	var hard := v.length() * weight
	match kind:
		"Stall":
			if hard > 160: _fell(at + Vector3.UP * .4, v.cross(Vector3.UP).normalized() * .4 + Vector3.UP, v.normalized())
		"Car":
			if hard < 25: return
			_dent(at, v.normalized() * clampf(hard / 300.0, .3, 1.3))
			var push := (v - Vector3.UP * v.y).normalized()
			rock.y += clampf(hard / 260.0, .2, 1.6) * signf(push.dot(global_basis.x) + .001)
			slide += push * clampf(hard / 1500.0, .02, .7)
			set_process(true)
			Fx.play("clang", at, -6)
			Fx.play("thud", at, -2)
		"Hydrant":
			if hard > 90: _burst()
			Fx.play("clang", at, -6)
		"Window":
			if hard > 4: _break(at, v.normalized())

func _process(d: float) -> void:
	if spray_t > 0:
		spray_t -= d
		noise.volume_db = lerpf(-40, -8, clampf(spray_t * .5, 0, 1))
		if spray_t < 1.6 and spray.emitting: spray.emitting = false
		if spray_t <= 0:
			noise.stop()
			spray.visible = false
			set_process(false)
	if kind == "Car":
		rock.y += (-rock.x * 90 - rock.y * 5) * d
		rock.x += rock.y * d
		var step := slide * minf(1, d * 9)
		if moved < .7:
			global_position += step
			moved += step.length()
		slide -= slide * minf(1, d * 9)
		for m in meshes: m.rotation.z = -clampf(rock.x, -.06, .06)
		if absf(rock.x) < .0004 and absf(rock.y) < .004 and slide.length() < .002:
			for m in meshes: m.rotation.z = 0
			dress.stir()
			set_process(false)

# ---------------------------------------------------------------- work beside the game
func _beside(job: Callable) -> Variant:
	var got := [null, 0]
	var id := WorkerThreadPool.add_task(func() -> void:
		var t := Time.get_ticks_usec()
		got[0] = job.call()
		got[1] = Time.get_ticks_usec() - t, true)
	await Prop.finish(id, get_tree(), dress.game.auto)
	Prop.works.append(got[1])
	return got[0]

## The stall: posts are cut through, the roof comes down over the goods. What is left standing is furniture from then on.
func _fell(at: Vector3, n: Vector3, dir: Vector3) -> void:
	if busy: return
	busy = true
	Fx.play("chop", at, 0)
	Fx.play("rip", at, -4)
	Fx.burst(at, dir, 14, Color("b49a78"), 4, 1.1)
	var inv := global_transform.affine_inverse()
	var l := inv.basis * n
	if l.y < 0: l = -l
	l = (l.normalized() * .55 + Vector3.UP).normalized()      # always through the posts, never down the middle
	var y := clampf((inv * at).y, 1.35, 1.75)
	var D := l.dot(Vector3(0, y, 0))
	var mats := [Mats.get_mat("wood_edge"), Mats.get_mat("wood_dark")]
	var all: Array = await _beside(func() -> Array: return Slicer.slice(parts, l, D, 0.0, mats[0], mats[1]))
	if not is_inside_tree(): return
	var tick := Time.get_ticks_usec()
	var from := Prop.new()                    # only lends its place and stuff
	from.game = dress.game
	from.kind = "Stall"
	from.stuff = "wood"
	from.mass = 74
	from.transform = global_transform
	for q: Slicer.Piece in all:
		var low := q.box.position.y < .3
		var p := Prop.piece(from, q)
		p.age = 0 if low else 1
		if low:                                # the counter keeps standing
			p.bars = true
			p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
			p.freeze = true
			var c: CollisionShape3D = p.get_child(0)
			c.shape = BoxShape3D.new()
			c.shape.size = Vector3(2.6, .89, 1.3)
			c.position = Vector3(0, .445, 0) - p.off
		p.age = 1
		dress.game.loose.add_child(p)
		if low: Prop.scraps.erase(p)
		else:
			p.linear_velocity = dir * .9 + Vector3.UP * .5
			p.angular_velocity = Vector3(randf_range(-.5, .5), 0, randf_range(-.5, .5)) + dir.cross(Vector3.DOWN) * .5
	from.free()
	dress.forget(self)
	Prop.cuts.append(Time.get_ticks_usec() - tick)

## An awning is part of its house. The first cut lifts it out of the house's model, and only then is it a thing of its own.
func _drop(at: Vector3, n: Vector3, dir: Vector3) -> void:
	if busy: return
	busy = true
	Fx.play("rip", at, 0)
	Fx.burst(at, dir, 12, Color("a8a294"), 3, 1.3)
	var l := n if absf(n.x) < .95 else Vector3(n.x, .5, 0).normalized()
	var D := l.dot(box.get_center().lerp(nearest(at), .6))
	var mats := [parts[0].mat, parts[0].mat]
	var room := box.grow(.05)
	var ink: Array = src[0]
	var shade: Array = src[1]
	var got: Array = await _beside(func() -> Array:
		var line := _pull(ink, room)
		var all := parts.duplicate()
		if line[1] != null: all.append({"mat": Mats.get_mat("outline"), "line": true, "v": line[1][0], "n": line[1][1], "uv": line[1][2], "c": line[1][3], "ix": line[1][4], "id": line[1][5]})
		return [Slicer.slice(all, l, D, 0.0, mats[0], mats[1]), line[0], _pull(shade, room)[0]])
	if not is_inside_tree(): return
	var tick := Time.get_ticks_usec()
	var house: MeshInstance3D = meshes[0]
	for i in house.mesh.get_surface_count():
		var m := house.mesh.surface_get_material(i)
		if m and m.resource_name.begins_with("awning"): house.set_surface_override_material(i, dress.nothing())
	if got[1]: meshes[1].mesh = got[1]
	if got[2] and meshes[2]: meshes[2].mesh = got[2]
	var from := Prop.new()
	from.game = dress.game
	from.kind = "Awning"
	from.stuff = "cloth"
	from.mass = 16
	for q: Slicer.Piece in got[0]:
		var p := Prop.piece(from, q)
		dress.game.loose.add_child(p)
		p.linear_velocity = dir * .5 + Vector3(-signf(p.position.x) * randf_range(.3, .8), .2, 0)
		p.angular_velocity = Vector3(randf_range(-.4, .4), 0, signf(p.position.x) * randf_range(.4, 1.0))
	from.free()
	dress.forget(self)
	Prop.cuts.append(Time.get_ticks_usec() - tick)

## Splits a list of triangles in what lies outside the room (as a mesh) and what lies inside (as arrays).
static func _pull(a: Array, room: AABB) -> Array:
	if a.is_empty(): return [null, null]
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var far := PackedByteArray()
	far.resize(v.size())
	for i in v.size(): far[i] = int(not room.has_point(v[i]))
	var keep := PackedInt32Array()
	var take := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		if far[ix[t]] + far[ix[t + 1]] + far[ix[t + 2]] == 0: take.append_array(ix.slice(t, t + 3))
		else: keep.append_array(ix.slice(t, t + 3))
	var b := a.duplicate()
	b[Mesh.ARRAY_INDEX] = keep
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	if take.is_empty() or a[Mesh.ARRAY_NORMAL] == null: return [m, null]
	var out := [PackedVector3Array(), PackedVector3Array(), PackedVector2Array(), PackedColorArray(), PackedInt32Array(), PackedInt32Array()]
	var to := {}
	var spot := {}
	for i in take:
		if not to.has(i):
			to[i] = out[0].size()
			out[0].append(v[i]); out[1].append(a[Mesh.ARRAY_NORMAL][i]); out[2].append(Vector2.ZERO); out[3].append(Color.WHITE)
			if not spot.has(v[i]): spot[v[i]] = spot.size()
			out[5].append(spot[v[i]])
		out[4].append(to[i])
	return [m, out]

## Pushes the skin in round the blow.
func _dent(at: Vector3, v: Vector3) -> void:
	if busy:
		more = [at, v]                         # one at a time; the last one waits
		return
	busy = true
	var inv := global_transform.affine_inverse()
	var p := inv * at
	var dir := inv.basis * v * .17
	var from := parts
	var got: Array = await _beside(func() -> Array:
		var new: Array[Dictionary] = []
		for q: Dictionary in from:
			var w: Dictionary = q.duplicate()
			var a: PackedVector3Array = q.v.duplicate()
			var n: PackedVector3Array = q.n.duplicate()
			var c: PackedColorArray = q.c.duplicate()
			for i in a.size():
				var o := a[i] - p
				var k := o.length() / .62
				if k >= 1: continue
				k = (1 - k * k) * (1 - k * k)
				a[i] += dir * k * (.75 + .5 * sin(o.x * 19 + o.y * 23 + o.z * 17))
				n[i] = (n[i] + o * k * -1.4).normalized()
				if not q.line: c[i] = c[i] * (1 - .45 * k)
			w.v = a; w.n = n; w.c = c
			new.append(w)
		return [new, Slicer._mesh(new, false), Slicer._mesh(new, true)])
	busy = false
	if not is_inside_tree(): return
	parts = got[0]
	meshes[0].mesh = got[1]
	if meshes.size() > 1: meshes[1].mesh = got[2]
	if more.size() > 0:
		var q := more
		more = []
		_dent(q[0], q[1])

# ---------------------------------------------------------------- water
func _burst() -> void:
	if spray_t > 3: return
	if spray == null: plumb()
	spray_t = 14.0
	spray.visible = true
	spray.emitting = true
	noise.play()
	set_process(true)

## Built while the street loads, so the first blow costs nothing.
func plumb() -> void:
	spray = GPUParticles3D.new()
	spray.amount = 1100
	spray.lifetime = 1.15
	spray.fixed_fps = 0
	spray.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
	spray.position = Vector3(0, .62, 0)
	spray.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 6, 8))
	var m := ParticleProcessMaterial.new()
	var out := -signf(global_position.x)                  # over the road
	m.direction = global_basis.inverse() * Vector3(out * .75, 1.0, .15)
	m.spread = 7
	m.damping_min = .2
	m.damping_max = 1.6
	m.initial_velocity_min = 5.2
	m.initial_velocity_max = 7.4
	m.gravity = Vector3(0, -12, 0)
	m.scale_min = .35
	m.scale_max = 1.25
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1, 1, 1, .9), Color(.8, .9, 1, .5), Color(.7, .8, 1, 0)])
	fade.offsets = PackedFloat32Array([0, .5, 1])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	m.color_ramp = ramp
	spray.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(.014, .10)
	var w := StandardMaterial3D.new()
	w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	w.albedo_color = Color(.66, .76, .95, .62)
	w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w.vertex_color_use_as_albedo = true
	var soft := GradientTexture2D.new()          # a drop drawn long by its speed
	soft.width = 16
	soft.height = 32
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(.5, .5)
	soft.fill_to = Vector2(.5, 0)
	soft.gradient = Gradient.new()
	soft.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	soft.gradient.offsets = PackedFloat32Array([.15, 1])
	w.albedo_texture = soft
	w.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = w
	spray.draw_pass_1 = q
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spray.layers = 4
	spray.emitting = false
	spray.visible = false
	add_child(spray)
	noise = AudioStreamPlayer3D.new()
	noise.stream = Fx.stream("water")
	noise.max_distance = 30
	noise.finished.connect(noise.play)
	add_child(noise)

# ---------------------------------------------------------------- glass
## The pane was never drawn; what you see of it is its teeth in the frame, and the splinters on the ground.
func _break(at: Vector3, dir: Vector3) -> void:
	if busy: return
	busy = true
	var out := global_basis.z
	var p := nearest(at)
	Fx.play("glass", p, 3)
	Fx.burst(p, out * .7 + dir * .2, 26, Color("a8c4e8"), 4, 1.0, .9)
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var r := RandomNumberGenerator.new()
	r.seed = hash(global_position)
	var w := box.size.x
	var h := box.size.y
	var hit := global_transform.affine_inverse() * p
	var rim: Array[Vector2] = []
	for e: Array in [[Vector2(-w, -h), Vector2(w, -h)], [Vector2(w, -h), Vector2(w, h)], [Vector2(w, h), Vector2(-w, h)], [Vector2(-w, h), Vector2(-w, -h)]]:
		var long: float = e[0].distance_to(e[1]) * .5
		var at_ := 0.0
		while at_ < long - .05:                     # slivers and broad teeth, no two alike
			rim.append((e[0] as Vector2).lerp(e[1], at_ / long) * .5)
			at_ += r.randf_range(.05, .16) if r.randf() < .5 else r.randf_range(.2, .5)
	for i in rim.size():
		var a := rim[i]
		var b := rim[(i + 1) % rim.size()]
		var broad := a.distance_to(b)
		var mid := a.lerp(b, r.randf_range(-.1, 1.1))
		var in_ := (Vector2(hit.x, hit.y) - mid)
		var tip := mid + in_.limit_length(1) * minf(broad * r.randf_range(.5, 1.9), in_.length() * .8)
		_shard(v, c, Vector3(a.x, a.y, 0), Vector3(b.x, b.y, 0), Vector3(tip.x, tip.y, r.randf_range(-.02, .03)), r.randf_range(.08, .26))
	var floor_y := .15 - global_position.y
	for i in 22:                                 # on the pavement
		var a := Vector3(r.randf_range(-w * .6, w * .6), floor_y + .004 + i * .0004, .2 + absf(r.randfn(0, .45)))
		var t := r.randf() * TAU
		var s := r.randf_range(.03, .13)
		_shard(v, c, a, a + Vector3(cos(t), 0, sin(t)) * s, a + Vector3(cos(t + .9), 0, sin(t + .9)) * s * r.randf_range(.5, 1.2), r.randf_range(.2, .5))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := MeshInstance3D.new()
	m.mesh = ArrayMesh.new()
	m.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.material_override = dress.glass()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.layers = 16
	m.visibility_range_end = 30
	add_child(m)
	dress.forget(self, true)
	if dress.game and dress.game.player: dress.game.on_noise(p, 9)

## One splinter: a pale face with a dark line round it, each a shade of its own.
static func _shard(v: PackedVector3Array, c: PackedColorArray, a: Vector3, b: Vector3, d: Vector3, light: float) -> void:
	var m := (a + b + d) / 3
	var n := (b - a).cross(d - a).normalized() * .003
	if n.z < 0 or absf(n.y) > .002 and n.y < 0: n = -n
	for q in [a, b, d]:
		v.append(q)
		c.append(Color(.02, .03, .06, .85))
	for q: Vector3 in [a, b, d]:
		v.append(q.lerp(m, .13) + n)
		c.append(Color(.34, .44, .60, light + .12) if q != d else Color(.74, .84, .98, light + .34))
