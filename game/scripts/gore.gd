class_name Gore extends Node3D
## Blood and parting bodies. Contract: docs/LIMBS.md
## Everything comes from fixed pools: one draw call each for drops, sheets in the air, lumps, ground stains and strands.
## Drops fly on the graphics card; the processor only says where, how fast and until when.
static var me: Gore
const WETTEST := .62                       # more than this and the machine under it is lost
static var wet := 0.0                      # how bloody your limbs and gun are, 0..1; the rain washes it off in about 40 s
const DROPS := 420
const SHEETS := 28
const BITS := 40
const STAINS := 180
const DECALS := 16
const PIECES := 12
const ROPES := 8
const KNOTS := 8                           # links per strand
const G := 11.0
const DRY := 40.0
var drops := MultiMesh.new()
var sheets := MultiMesh.new()
var bits := MultiMesh.new()
var stains := MultiMesh.new()
var links := MultiMesh.new()
var at := {}                               # MultiMesh -> next free place
var flesh := ShaderMaterial.new()
var clocks: Array[ShaderMaterial] = []     # everything that flies or grows by itself needs the time
var now := 1.0
var busy := 0.0                            # until when something moves: after that nothing is computed
var decals: Array[Decal] = []
var marks: Array[Texture2D] = []
var decal_i := 0
var pieces: Array[Severed] = []
var ropes: Array[Rope] = []
var springs: Array[Spring] = []            # open vessels
var mine: Array[GeometryInstance3D] = []   # your limbs and gun
var shown := 0.0
var ray := PhysicsRayQueryParameters3D.new()
var game: Game
var strain_k := 0.0
var strain_t := 0.0
var warm := 0.0

class Rope:
	var p := PackedVector3Array()
	var o := PackedVector3Array()
	var a: Node                              # Clockman or Severed
	var a_bone := ""
	var a_at := Vector3.ZERO
	var b: Node
	var b_bone := ""
	var b_at := Vector3.ZERO
	var seg := .07
	var thick := .02
	var t := 0.0
	var live := false
class Spring:
	var who: Node
	var bone := ""
	var p := Vector3.ZERO
	var n := Vector3.UP
	var force := 1.0
	var t := 0.0
	var next := 0.0

func _ready() -> void:
	me = self
	wet = 0.0
	game = get_parent() as Game
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	process_priority = 25
	var art: Node = load("res://assets/gore/gore.glb").instantiate()
	var shapes: Texture2D = load("res://assets/gore/blood.png")
	flesh.shader = preload("res://shaders/flesh.gdshader")
	flesh.set_shader_parameter("fibre", load("res://assets/gore/flesh.png"))
	var ball := SphereMesh.new()
	ball.radius = .5
	ball.height = 1.0
	ball.radial_segments = 6
	ball.rings = 3
	var quad := QuadMesh.new()
	_pool(drops, ball, DROPS, "drops")
	var m := _pool(bits, (art.find_child("Bit", true, false) as MeshInstance3D).mesh, BITS, "drops")
	m.set_shader_parameter("lump", 1.0)
	_pool(sheets, quad, SHEETS, "spray").set_shader_parameter("shapes", shapes)
	m = _pool(stains, quad, STAINS, "stain", 2)
	m.set_shader_parameter("shapes", shapes)
	m.set_shader_parameter("paint", Mats.PAINT)
	if game: m.set_shader_parameter("mirror", game.street.mirror.get_texture())
	m.render_priority = -1
	_pool(links, (art.find_child("Link", true, false) as MeshInstance3D).mesh, ROPES * KNOTS, "")
	art.free()
	for i in 6: marks.append(load("res://assets/gore/mark%d.png" % i))
	for i in DECALS:
		var d := Decal.new()
		d.visible = false
		d.cull_mask = 1 | 16
		d.upper_fade = .02
		d.lower_fade = .02
		d.normal_fade = .35
		d.distance_fade_enabled = true
		d.distance_fade_begin = 24
		d.distance_fade_length = 6
		add_child(d)
		decals.append(d)
	for i in ROPES: ropes.append(Rope.new())
	_warm()

func _pool(mm: MultiMesh, mesh: Mesh, n: int, shader: String, layer := 1) -> ShaderMaterial:
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = shader != ""
	mm.use_colors = shader == "stain"
	mm.mesh = mesh
	mm.instance_count = n
	at[mm] = 0
	var i := MultiMeshInstance3D.new()
	i.multimesh = mm
	i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	i.layers = layer
	i.custom_aabb = AABB(Vector3(-40, -5, -80), Vector3(80, 40, 120))
	var m := flesh
	if shader != "":
		m = ShaderMaterial.new()
		m.shader = load("res://shaders/%s.gdshader" % shader)
		clocks.append(m)
		for k in n: mm.set_instance_custom_data(k, Color(-99, .01, 0, 0))
	else:
		for k in n: mm.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	i.material_override = m
	add_child(i)
	mm.visible_instance_count = 1             # never nothing: so the first blood of the game does not stutter
	return m

## Everything is drawn once, too small to see, while the street is still loading.
func _warm() -> void:
	now = 1.0
	_time()
	for mm: MultiMesh in [drops, bits, sheets]:
		mm.set_instance_transform(0, Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, 9), Vector3.ZERO), Vector3(0, 1.6, -3)))
		mm.set_instance_custom_data(0, Color(1, 9, .001, 0))
	stain(Vector3(0, 0, -3), Vector3.UP, Vector3.RIGHT, 0, .01, 0, .01, .01)
	links.set_instance_transform(0, Transform3D(Basis.from_scale(Vector3.ONE * .001), Vector3(0, .5, -3)))
	_mark(Vector3(0, 0, -3), Vector3.UP, Vector3.RIGHT, 0, .02, null)
	warm = 1.0

func _next(mm: MultiMesh) -> int:
	var i: int = at[mm]
	at[mm] = (i + 1) % mm.instance_count
	mm.visible_instance_count = maxi(mm.visible_instance_count, i + 1)
	return i

func _time() -> void:
	for m in clocks: m.set_shader_parameter("now", now)

func _process(d: float) -> void:
	now += d
	if warm > 0:
		warm -= d
	if now < busy + .1 or Engine.get_process_frames() % 12 == 0: _time()      # old stains only fade: a few times a second is plenty
	elif now > busy + .2 and drops.visible_instance_count > 1:   # nothing in the air: nothing to draw
		for mm: MultiMesh in [drops, bits, sheets]:
			mm.visible_instance_count = 1
			at[mm] = 0
	for i in range(springs.size() - 1, -1, -1):
		if not _pump(springs[i], d): springs.remove_at(i)
	_ropes(d)
	if strain_t > 0:
		strain_t -= d
		if strain_t <= 0: strain_k = 0
	_wash(d)

# ---------------------------------------------------------------- blood in the air
static func _drop(p: Vector3, v: Vector3, life: float, size: float, stretch := .22, delay := 0.0) -> void:
	var i := me._next(me.drops)
	me.drops.set_instance_transform(i, Transform3D(Basis(v, Vector3(G, 0, 0), Vector3.ZERO), p))
	me.drops.set_instance_custom_data(i, Color(me.now + delay, life, size, stretch))
	me.busy = maxf(me.busy, me.now + delay + life)

static func _bit(p: Vector3, v: Vector3, size: float, lie := 9.0) -> void:
	var i := me._next(me.bits)
	var life := _fall_time(p, v)
	me.bits.set_instance_transform(i, Transform3D(Basis(v, Vector3(G, randf_range(6, 20), lie), Vector3.ZERO), p))
	me.bits.set_instance_custom_data(i, Color(me.now, life, size, 0))
	me.busy = maxf(me.busy, me.now + life + lie)

static func _sheet(p: Vector3, v: Vector3, size: float, secs := .26) -> void:
	var i := me._next(me.sheets)
	me.sheets.set_instance_transform(i, Transform3D(Basis(v, Vector3.ZERO, Vector3.ZERO), p))
	me.sheets.set_instance_custom_data(i, Color(me.now, secs, size, 2 + randi() % 2))
	me.busy = maxf(me.busy, me.now + secs)

## Seconds until something thrown like this reaches the street.
static func _fall_time(p: Vector3, v: Vector3) -> float:
	var h := maxf(p.y - Game.ground(p + Vector3(v.x, 0, v.z) * .4), .01)
	return clampf((v.y + sqrt(v.y * v.y + 2 * G * h)) / G, .05, 2.0)

static func _any(a: float) -> Vector3: return Vector3(randf_range(-a, a), randf_range(-a, a), randf_range(-a, a))

## Blood thrown from a wound. dir: where the blow was going; amount 1 = a bullet, 2 a slash, 3 something comes off.
static func hit(p: Vector3, dir: Vector3, amount := 1.0) -> void:
	if me == null or not me.is_inside_tree(): return
	dir = dir.normalized()
	var n := int(13 * amount + 6)
	var up := Vector3.UP * .9
	for i in n:
		var v := (dir * randf_range(.8, 5.2) + up * randf_range(0, 1.6) + _any(1.25)) * (.75 + amount * .14)
		var s := randf()
		_drop(p + _any(.05), v, minf(_fall_time(p, v), 1.1), lerpf(.009, .040, s * s * s * s) * (1 + amount * .08), .30)
	for i in int(3 + amount * 1.5):               # a little comes back towards the blow
		var v := -dir * randf_range(.8, 2.6) + up * randf_range(.2, 1.3) + _any(.9)
		_drop(p, v, _fall_time(p, v), randf_range(.008, .020))
	_sheet(p, dir * 2.2 + Vector3.UP * .5 + _any(.4), .34 + amount * .19)
	if amount > 1.4: _sheet(p, dir * 1.2 + Vector3.UP * 1.6 + _any(.8), .25 + amount * .13, .32)
	_land(p, dir, amount)
	near(p, amount * .07)

## Where it lands: on a wall behind, else on the street in front, always drawn out along the way it flew.
static func _land(p: Vector3, dir: Vector3, amount: float) -> void:
	var flat := Vector3(dir.x, 0, dir.z)
	var l := flat.length()
	flat = flat / l if l > .05 else Vector3(randf() - .5, 0, randf() - .5).normalized()
	var reach := 1.2 + amount * .7
	var h := _see(p, p + (dir + Vector3.DOWN * .12).normalized() * reach * 1.25)
	if h:
		var s := clampf(.45 + h.position.distance_to(p) * .22 + amount * .12, .4, 1.35)
		_mark(h.position, h.normal, dir, -1, s, h.collider)
		if absf(h.normal.y) < .5 and amount > 1.6 and h.position.y > 1.0: _mark(h.position + Vector3.DOWN * .12, h.normal, dir, 0, s, h.collider)
		reach = h.position.distance_to(p) * .8
	for i in 1 + int(amount * .9):
		var r := randf_range(.35, .95) * reach * (.55 if l < .3 else 1.0)
		var to := p + flat.rotated(Vector3.UP, randfn(0, .28)) * r
		to.y = Game.ground(to)
		stain(to, Vector3.UP, to - Vector3(p.x, to.y, p.z), 4 + randi() % 4 if r > .5 else randi() % 4, randf_range(.35, .62) * (.75 + amount * .16), .16 + r * .16)
	if amount > 1.2:
		var u := Vector3(p.x, Game.ground(p), p.z) + _any(.2) * Vector3(1, 0, 1)
		stain(u, Vector3.UP, _any(1), randi() % 4, .32 + amount * .10, .35)

static func _see(a: Vector3, b: Vector3) -> Dictionary:
	me.ray.from = a
	me.ray.to = b
	me.ray.collision_mask = 1 | 2
	return me.get_world_3d().direct_space_state.intersect_ray(me.ray)

# ---------------------------------------------------------------- blood where it stays
## On the street. dir: picture's right side. pool > 0: spreads over that many seconds.
static func stain(p: Vector3, n: Vector3, dir: Vector3, cell: int, size: float, delay := 0.0, grow := .10, strength := 1.0, pool := 0.0, long := 1.0) -> void:
	if me == null: return
	var i := me._next(me.stains)
	var x := dir - n * dir.dot(n)
	x = x.normalized() if x.length_squared() > 1e-4 else n.cross(Vector3.FORWARD).normalized()
	if p.y > .1 and absf(p.x) > 3.62 and absf(p.x) < 3.62 + size * .42: p.x = signf(p.x) * (3.62 + size * .42)       # does not hang over the kerb
	if cell < 4 and size < .9: x = x.rotated(n, randf() * TAU)
	var b := Basis(x * size * long, n.cross(x) * size * (1.0 if cell >= 10 or randf() < .5 else -1.0), n)
	if b.determinant() < 0: b = Basis(b.x, -b.y, b.z)
	me.stains.set_instance_transform(i, Transform3D(b, p + n * (.010 + .00016 * (i % 60))))
	me.stains.set_instance_custom_data(i, Color(cell, me.now + delay, pool if pool > 0 else grow, strength))
	me.stains.set_instance_color(i, Color(.55 if pool > 0 else 1.0, 1.0 if n.y > .5 else 0.0, 1.0 if pool > 0 else 0.0))
	me.busy = maxf(me.busy, me.now + delay + maxf(pool, grow))

## On walls and things: wraps round whatever is there and moves along with it. what: 0 runs down, 1 spray, -1 picks by angle.
static func _mark(p: Vector3, n: Vector3, dir: Vector3, what: int, size: float, on: Node) -> void:
	var d := me.decals[me.decal_i]
	if not is_instance_valid(d):               # its prop was destroyed with it
		d = Decal.new()
		d.cull_mask = 1 | 16
		me.decals[me.decal_i] = d
		me.add_child(d)
	me.decal_i = (me.decal_i + 1) % DECALS
	var slant := dir - n * dir.dot(n)
	if what < 0: what = 1 if slant.length() > .55 else 2 if randf() < .6 or absf(n.y) > .5 else 0
	var y := n
	var x: Vector3
	if what == 0: x = y.cross(Vector3.UP).normalized()
	else: x = slant.normalized() if slant.length() > .1 else y.cross(Vector3.UP if absf(y.y) < .9 else Vector3.RIGHT).normalized()
	if what == 2: x = x.rotated(y, randf() * TAU)
	var t: Texture2D = me.marks[what * 2 + randi() % 2]
	d.texture_albedo = t
	d.texture_emission = t
	d.emission_energy = .05
	d.visible = true
	d.size = Vector3(size, .34, size)
	var to: Node = on if on is RigidBody3D else me
	if d.get_parent() != to: d.reparent(to, false)
	d.global_transform = Transform3D(Basis(x, y, x.cross(y)).orthonormalized(), p)

static func pool(p: Vector3, size := 1.0) -> void:
	p.y = Game.ground(p)
	stain(p, Vector3.UP, _any(1), 12 + randi() % 2, size * randf_range(1.15, 1.45), .2, .1, 1.0, 11.0)
	stain(p + _any(.25) * Vector3(1, 0, 1), Vector3.UP, _any(1), randi() % 4, size * .9, .1)

static func smear(a: Vector3, b: Vector3, k := 1.0) -> void:
	var v := b - a
	v.y = 0
	var m := (a + b) * .5
	m.y = Game.ground(m)
	stain(m, Vector3.UP, v, 10 + randi() % 2, .34 * k + .08, 0, .05, .85, 0, clampf(v.length() / (.34 * k + .08) * 1.9, 1, 3.2))

## A body hits the street or a wall.
static func slap(p: Vector3, v: Vector3, k: float) -> void:
	var dir := v.normalized()
	var h := _see(p, p + dir * .9)
	if h: _mark(h.position, h.normal, dir, 0 if absf(h.normal.y) < .5 and k > .7 else -1, .55 + k * .55, h.collider)
	for i in int(8 * k) + 3:
		var w := (dir * -.25 + _any(1)) * randf_range(1, 2.8) + Vector3.UP * randf_range(.4, 1.8)
		_drop(p, w, _fall_time(p, w), randf_range(.012, .036))
	var g := Vector3(p.x, Game.ground(p), p.z)
	if p.y - g.y < .8: stain(g, Vector3.UP, v, 4 + randi() % 4 if Vector2(v.x, v.z).length() > 3 else randi() % 4, .5 + k * .35)
	Fx.play("wet%d" % (randi() % 2), p, -9 + k * 5)
	near(p, .05 * k)

# ---------------------------------------------------------------- blood on people
## On you: what happens within arm's reach sticks to the limbs.
static func near(p: Vector3, k: float) -> void:
	if me.game == null or me.game.player == null: return
	var l := p.distance_to(me.game.player.cam.global_position)
	wet = minf(WETTEST, wet + k * clampf(1.6 - l * .45, 0, 1))

func _wash(d: float) -> void:
	if wet > 0: wet = maxf(0, wet - d / DRY)
	if absf(wet - shown) < .012 and (wet > 0 or shown == 0): return
	if mine.is_empty() or not is_instance_valid(mine[0]):
		mine.clear()
		if game == null or game.player == null: return
		for r: Node in [game.player.limbs, game.player.gun]:
			for g: GeometryInstance3D in r.find_children("*", "GeometryInstance3D", true, false): mine.append(g)
	shown = wet
	for g in mine:
		if is_instance_valid(g): g.set_instance_shader_parameter("blood", wet)

## A bloody place on a man. Kept as a place on his resting body, so it moves with him however he bends.
static func wound(man: Clockman, p: Vector3, dir: Vector3, how: String) -> void:
	if me == null: return
	var best := ""
	var far := 9.0
	for n: String in Clockman.FLESH:
		if man.gone >> Parts.OF[n] & 1: continue
		var t := man.bone_at(n)
		var q := Geometry3D.get_closest_point_to_segment(p, t.origin, t * Vector3(0, Clockman.FLESH[n][1], 0))
		if q.distance_to(p) < far:
			far = q.distance_to(p)
			best = n
	if best == "": return
	var sharp := how not in ["gun", "head", "shield", "prop", "held", "bled"]
	var local := man.bone_at(best).affine_inverse() * p
	local = local.limit_length(.32)
	var rest: Vector3 = man.sk.get_bone_global_rest(man.body.id[best]) * local
	# on the skin, on the side the blow came from
	var from := (man.sk.global_basis * man.sk.get_bone_global_pose(man.body.id[best]).basis).inverse() * -dir
	rest += man.sk.get_bone_global_rest(man.body.id[best]).basis * from.normalized() * .10
	man.wounds[man.wound_i % 4] = Vector4(rest.x, rest.y, rest.z, .32 if sharp else .21)
	man.wound_i += 1
	paint_wounds(man.meshes, man.wounds)
	hit(p, dir, 1.5 if sharp else 1.5 if how == "head" else 1.1)
	Fx.play("wet%d" % (randi() % 2), p, -4 if sharp else -9)

static func paint_wounds(on: Array[MeshInstance3D], w: Array[Vector4]) -> void:
	for m in on:
		for i in 4: m.set_instance_shader_parameter("wound%d" % i, w[i])

# ---------------------------------------------------------------- coming apart
## He is being pulled in two: k 0..1. The joint gives, the cloth opens, blood comes from k .5 on.
static func strain(man: Clockman, k: float, how := "", dir := Vector3.ZERO) -> void:
	if how == "":                              # the player knows where the Fan has hooked in
		var h: Variant = man.player.get("tear_how") if man.player else null
		how = h if h is String and Parts.CUTS.has(h) else "waist"
		if dir == Vector3.ZERO and man.player and man.player.has_method("_tear_dir"): dir = man.player.cam.global_basis * man.player._tear_dir()
	if me == null or not man.kit.has("rims") or not man.kit.rims.has(how) or not man.whole(how): return
	var rim: Dictionary = man.kit.rims[how]
	var n: Vector3 = rim.B.y
	var pull: Vector3 = (man.model.global_basis.inverse() * dir).normalized() if dir != Vector3.ZERO else n
	pull = (pull + n).normalized()
	var give: float = {"waist": .17, "head": .085}.get(how, .11)
	var e := k * k
	man.body.tug[how] = pull * give * e + _any(.012) * k
	man.strained = .12
	var was := me.strain_k
	me.strain_k = k
	me.strain_t = .15
	var c := hole(man, how)
	if was < .12 and k >= .12: Fx.play("rip", c, -5)
	if was < .55 and k >= .55: Fx.play("tear", c, -4)
	if k > .35:                                # the wound opens all round the seam
		var slot := 3
		man.wounds[slot] = Vector4(rim.o.x, rim.o.y, rim.o.z, rim.R * lerpf(1.0, 1.9, (k - .35) / .65))
		if Engine.get_process_frames() % 4 == 0: paint_wounds(man.meshes, man.wounds)
	if k > .5 and randf() < (k - .4) * .9:
		var B := man.model.global_basis
		var a := randf() * TAU
		var side: Vector3 = rim.B * Vector3(cos(a), 0, sin(a))
		var p: Vector3 = c + B * side * rim.R * .95
		var v: Vector3 = B * side * randf_range(.4, 1.9) * k + Vector3.DOWN * .2
		_drop(p, v, _fall_time(p, v), randf_range(.012, .034) * (.6 + k * .5), .3)
		if randf() < .16:
			var g := Vector3(p.x, 0, p.z) + v * .3
			g.y = Game.ground(g)
			stain(g, Vector3.UP, v, randi() % 4, randf_range(.12, .34), .4)

## Where a cut goes through him now.
static func hole(who: Node, how: String) -> Vector3:
	var man := who as Clockman
	var b: String = Parts.CUTS[how][2]
	if man:
		if man.gone & Parts.bits(how) and how == "waist": return man.bone_at("chest") * Vector3(0, -.26, 0)
		if man.gone & Parts.bits(how): b = "chest" if how in ["head", "armL", "armR"] else "hips"
		var rest: Transform3D = man.sk.get_bone_global_rest(man.body.id[b])
		return man.bone_at(b) * (rest.affine_inverse() * (man.kit.rims[how].o as Vector3))
	return who.bone_at(b).origin

## Takes a part off: "head", "armL", "armR", "legL", "legR", "waist". Works on held, standing and fallen men.
## normal: of the cutting plane (kept for the callers), dir: where the part goes. True when it happened.
static func cut(man: Clockman, how: String, _normal: Vector3, dir: Vector3) -> bool:
	if Parts.CUTS.has(how) and man.alive() and not man.whole(how): how = "waist"      # that one is off already: now the rest
	if me == null or not Parts.CUTS.has(how) or not man.kit.has("off") or not man.whole(how) or not man.kit.off.Clockman.has(how): return false
	var dead := man.state == Clockman.S.DEAD
	var held := man.state == Clockman.S.HELD
	var c := hole(man, how)
	dir = dir.normalized() if dir.length_squared() > .01 else Vector3.UP
	var out := (man.sk.global_basis * (man.kit.rims[how].B.y as Vector3)).normalized() if not dead else (c - man.middle()).normalized()
	if dead:
		man._lie(false)
		man.smooth.place(man.sk)
	var rim: Dictionary = man.kit.rims[how]
	man.wounds[3] = Vector4(rim.o.x, rim.o.y, rim.o.z, rim.R * (2.7 if how != "waist" else 2.0))
	# the part that goes
	var burst := how == "head" and man.fell == "head" and randf() < .45
	var v := dir * (3.4 if how != "waist" else 1.8) + out * (1.5 if held else 1.1) + Vector3.UP * (1.8 if how != "waist" else .3)
	if how == "head": v = dir * 2.4 + Vector3.UP * 3.2
	var p: Severed = null
	if burst:
		for m in man.meshes:
			if m.name == "Own": m.visible = false
		for i in 9: _bit(c + Vector3.UP * .1 + _any(.07), dir * randf_range(1, 4) + Vector3.UP * randf_range(1, 3) + _any(1.6), randf_range(.03, .075))
	else:
		p = Severed.make(man, how, v, (dir.cross(Vector3.UP) * -1.0 + _any(.6)) * (7.0 if how == "head" else 4.0 if how != "waist" else 1.2))
		me._keep(p)
	man.gone |= Parts.bits(how)
	for m in man.meshes: m.set_instance_shader_parameter("gone", float(man.gone))
	paint_wounds(man.meshes, man.wounds)
	me._cap(man, how)
	# the man that stays
	if dead: man._ragdoll()
	elif how in ["waist", "head"]:
		man.die(-dir * (.9 if held else 1.4) + (Vector3.UP * .6 if how == "waist" else Vector3.ZERO), man.fell if man.fell != "" else "torn")
	else:
		man.hp = minf(man.hp, 30.0) if man.hp > 0 else 0.0
		man.aiming = 0
		man.burst = 0
		if man.hp > 0:
			if how.begins_with("leg") and not held:
				man.writhe = 4.2
				man.die(dir * 1.6 + Vector3.UP * .4, "torn")
			else:
				man.bleed = 4.6
				if not held:
					man.state = Clockman.S.STUN
					man.st = 0
					man.stunned = 99
					man.body.impulse(Vector3(randf_range(-6, 6), 0, 9 if how == "armL" else -9), Vector3.ZERO)
	# blood: one big throw, then the pulse of open vessels on both ends
	hit(c, (dir + out * .7).normalized(), 3.2 if how != "waist" else 4.2)
	for i in 5 if how != "waist" else 11: _bit(c + _any(.06), (dir + out) * randf_range(.4, 1.8) + Vector3.UP * randf_range(.5, 2.4) + _any(1.4), randf_range(.022, .060))
	me._open(man, how, 1.0)
	if p:
		me._open(p, how, .45)
		var many := 4 if how == "waist" else 2
		for i in many: me._rope(man, p, how, i)
	Fx.play("tear", c, -1)
	Fx.play("bone", c, -4)
	Fx.play("splash", c, -5)
	near(c, .35)
	return true

func _keep(p: Severed) -> void:
	pieces.append(p)
	if pieces.size() <= PIECES: return
	var o: Severed = pieces.pop_front()
	if is_instance_valid(o): o.queue_free()

func _cap(man: Clockman, how: String) -> void:
	if not man.kit.caps.has(how + "A"): return
	var src := man.meshes[0]
	var m := MeshInstance3D.new()
	m.mesh = man.kit.caps[how + "A"]
	m.skin = src.skin
	src.get_parent().add_child(m)
	m.transform = src.transform
	m.skeleton = src.skeleton
	m.material_override = flesh
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = src.custom_aabb
	m.name = "Torn" + how
	man.meshes.append(m)
	if how == "waist":                         # the ends of lost legs went with the lower half
		for o in man.meshes:
			if String(o.name) in ["TornlegL", "TornlegR"]: o.visible = false

func _open(who: Node, how: String, force: float) -> void:
	if springs.size() > 14: springs.pop_front()
	var s := Spring.new()
	s.who = who
	s.force = force
	var piece := who is Severed
	var part: Array = Parts.CUTS[how]
	s.bone = part[2] if piece else ("chest" if how in ["head", "armL", "armR", "waist"] else "hips")
	var man := (who as Clockman)
	var rest: Transform3D = who.sk.get_bone_global_rest(who.sk.find_bone(s.bone))
	var rims: Dictionary = man.kit.rims[how] if man else {}
	if man:
		s.p = rest.affine_inverse() * (rims.o as Vector3)
		s.n = rest.basis.inverse() * (rims.B.y as Vector3)
	else: s.n = Vector3.DOWN if how != "waist" else Vector3.UP
	springs.append(s)

## An open vessel: strong pulses that get weaker, then drops. False when it has run dry.
func _pump(s: Spring, d: float) -> bool:
	if not is_instance_valid(s.who) or s.who.is_queued_for_deletion(): return false
	s.t += d
	s.next -= d
	if s.t > 13: return false
	if s.next > 0: return true
	if s.who.get("lying") and s.t > 5: return false
	var f := s.force * exp(-s.t * .38)
	var x: Transform3D = s.who.bone_at(s.bone)
	var p: Vector3 = x * s.p
	var n: Vector3 = (x.basis * s.n).normalized()
	if f > .12:
		s.next = .40 + s.t * .03
		var w := n * (1.0 + 3.0 * f) + Vector3.UP * .7 * f + _any(.25)
		for i in int(4 + 9 * f):                 # one beat: a rope of drops, thick first
			var q := float(i) / 12
			var v := w * (1.0 - q * .45) + _any(.22)
			_drop(p + _any(.02), v, _fall_time(p, v), randf_range(.012, .034) * (.6 + .5 * f), .40, q * .16)
		if f > .45: _sheet(p, w * .7, .30 * f + .12, .24)
		var g := p + Vector3(w.x, 0, w.z) * _fall_time(p, w) * .8
		g.y = Game.ground(g)
		stain(g, Vector3.UP, w, 4 + randi() % 4 if f > .4 else randi() % 4, .24 + .34 * f, _fall_time(p, w))
	else:
		s.next = randf_range(.16, .5) + s.t * .03
		if p.y - Game.ground(p) > .25: 
			_drop(p + _any(.05), Vector3.DOWN * .1, _fall_time(p, Vector3.ZERO), randf_range(.016, .028), .3)
			if randf() < .4:
				var g := Vector3(p.x, Game.ground(p), p.z) + _any(.12) * Vector3(1, 0, 1)
				stain(g, Vector3.UP, _any(1), randi() % 4, randf_range(.10, .22), .45)
				if randf() < .5: Fx.play("drip", g, -20)
	return true

# ---------------------------------------------------------------- strands between the halves
func _rope(a: Node, b: Node, how: String, i: int) -> void:
	var r: Rope = null
	for o in ropes:
		if not o.live:
			r = o
			break
	if r == null:
		r = ropes[0]
		for o in ropes:
			if o.t > r.t: r = o
	r.a = a
	r.b = b
	r.a_bone = "chest" if how in ["head", "armL", "armR", "waist"] else "hips"
	r.b_bone = Parts.CUTS[how][2]
	var man := a as Clockman
	var rim: Dictionary = man.kit.rims[how]
	var x: float = randf_range(-.55, .55)
	var on: Vector3 = rim.o + rim.B * Vector3(x, 0, randf_range(-.75, .2)) * rim.R
	r.a_at = man.sk.get_bone_global_rest(man.body.id[r.a_bone]).affine_inverse() * on
	r.b_at = man.sk.get_bone_global_rest(man.body.id[r.b_bone]).affine_inverse() * on
	r.thick = randf_range(.026, .048) if how == "waist" and i < 2 else randf_range(.007, .018)
	r.seg = randf_range(.070, .135) if how == "waist" else randf_range(.03, .045)
	r.p.resize(KNOTS + 1)
	r.o.resize(KNOTS + 1)
	var p0: Vector3 = a.bone_at(r.a_bone) * r.a_at
	var p1: Vector3 = b.bone_at(r.b_bone) * r.b_at
	for k in KNOTS + 1:
		r.p[k] = p0.lerp(p1, float(k) / KNOTS) + _any(.02)
		r.o[k] = r.p[k]
	r.t = 0
	r.live = true

func _ropes(d: float) -> void:
	for n in ROPES:
		var r := ropes[n]
		if not r.live: continue
		r.t += d
		var bad := not is_instance_valid(r.a)
		if r.b != null and not is_instance_valid(r.b): r.b = null
		if bad:
			r.live = false
			for k in KNOTS: links.set_instance_transform(n * KNOTS + k, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			continue
		var h := clampf(d, .001, .033)
		var p0: Vector3 = r.a.bone_at(r.a_bone) * r.a_at
		var damp := exp(-1.6 * h)
		for k in KNOTS + 1:
			var was := r.p[k]
			r.p[k] += (r.p[k] - r.o[k]) * damp + Vector3.DOWN * 9.8 * h * h
			r.o[k] = was
		var p1 := Vector3.ZERO
		if r.b:
			p1 = r.b.bone_at(r.b_bone) * r.b_at
			if p0.distance_to(p1) > r.seg * KNOTS * 1.55:            # snaps
				_drop(p1, _any(1.5), .5, .03)
				hit(r.p[KNOTS / 2], _any(1), .5)
				Fx.play("wet%d" % (randi() % 2), p1, -12)
				r.b = null
		for it in 5:
			r.p[0] = p0
			if r.b: r.p[KNOTS] = p1
			for k in KNOTS:
				var v := r.p[k + 1] - r.p[k]
				var l := maxf(v.length(), .001)
				var c := v * ((l - r.seg) / l) * .5
				if l < r.seg: c *= .3
				r.p[k] += c
				r.p[k + 1] -= c
		for k in KNOTS + 1:
			var g := Game.ground(r.p[k]) + r.thick * .6
			if r.p[k].y < g:
				r.p[k].y = g
				r.o[k] = r.o[k].lerp(r.p[k], .5)
		links.visible_instance_count = maxi(links.visible_instance_count, (n + 1) * KNOTS)
		for k in KNOTS:
			var v := r.p[k + 1] - r.p[k]
			var y := v.normalized()
			var x := y.cross(Vector3(.3, .2, .9)).normalized()
			var thin := r.thick * (1.0 if r.thick > .02 else 1.0 - .5 * k / KNOTS) * clampf(r.seg / maxf(v.length(), .01), .55, 1.2)
			links.set_instance_transform(n * KNOTS + k, Transform3D(Basis(x * thin, v, x.cross(y) * thin), r.p[k]))
		if r.t > 3 and r.a.get("lying") or r.t > 14: r.live = false     # stays as it lies
