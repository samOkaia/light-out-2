class_name Prop extends RigidBody3D
## Loose thing: moves when shot, hit, walked into or thrown; falls apart where it is cut.
## The furniture of the street (dress.gd) stands frozen and is drawn with its group until somebody touches it, so it costs nothing.
const GEAR := preload("res://assets/gear.glb")
const Slicer := preload("res://scripts/slicer.gd")
# weight, radius (or half width), height
const KIND := {"TinA": [.25, .055, .13], "TinB": [.25, .062, .10], "TinC": [.6, .11, .24], "Bottle": [.4, .04, .28], "Crate": [9., .28, .56], "Bin": [7., .25, .80], "Plank": [.8, .25, .024], "Barrier": [24., .30, 1.05], "Shield": [22., .13, 1.3]}
# the scanned things: weight, half width for the claw, stuff, thickness of the walls (0 = solid), stands in the way
const STUFF := {"Barrel": [48., .37, "wood", .022, true], "Bucket": [3., .17, "wood", 0., false], "Ladder": [13., .28, "wood", 0., true], "Planter": [11., .22, "wood", 0., false], "Trunk": [30., .28, "wood", .018, true], "Chest": [13., .22, "wood", .014, false],
	"Bench": [27., .28, "wood", 0., true], "CaseA": [7., .14, "card", .008, false], "CaseB": [7., .14, "card", .008, false], "CanA": [11., .28, "metal", .006, true], "CanB": [11., .28, "metal", .006, true], "Lid": [2.2, .12, "metal", .005, false],
	"Bag": [6., .24, "soft", 0., false], "Box": [3.5, .22, "card", .007, false], "Truck": [17., .28, "metal", 0., true], "Tyre": [9., .16, "rubber", 0., false], "Drum": [22., .30, "metal", .008, true], "Clock": [64., .28, "wood", .02, true],
	"Commode": [72., .36, "wood", .02, true], "Rocker": [12., .32, "wood", 0., true], "Stave": [1.4, .07, "wood", 0., false], "Staves": [5., .20, "wood", 0., false], "Can": [.2, .06, "metal", .003, false], "Lamp": [4., .15, "metal", .006, false], "Rat": [.4, .05, "soft", 0., false]}
const OWN := {"Crate": ["wood", 0.], "Plank": ["wood", 0.], "Barrier": ["wood", 0.], "Bin": ["metal", .006], "TinA": ["metal", .003], "TinB": ["metal", .003], "TinC": ["metal", .004], "Bottle": ["glass", 0.], "Shield": ["metal", .012]}
# stuff: colour of the cut, of the inside, sound of the cut, sound of a knock, splinters
const FACE := {"wood": ["wood_edge", "wood_dark", "chop", "knock", "b49a78"], "metal": ["steel_edge", "iron_dark", "shear", "tin", "c4d0e8"], "card": ["sack", "sack", "rip", "thud", "a89878"], "soft": ["sack", "goods", "rip", "thud", "3a3c46"], "rubber": ["rubber", "goods", "rip", "thud", "2c2e36"], "glass": ["bottle", "goods", "glass", "tin", "58b0b0"], "cloth": ["awning_a", "awning_a", "rip", "thud", "8a8678"]}
const FOES := {"Charge": [1.5, .06, .18, "metal"], "BoilerDoor": [14., .17, .27, "metal"]}     # weight, half width, height, stuff: what comes off Noonday's men (foe_kit.gd)
const AGAIN := 2                           # how often a piece can be cut once more
const KEEP := 26                           # pieces that may lie about; older ones go when nobody looks
const LEAST := .16                         # metres: nothing shorter is cut
const AT_ONCE := 5                         # things one blow can cut
static var blow_at := -99
static var blow_n := 0
static var turn := -1                      # one thing falls apart per tick: no hitch
static var plans := {}                     # kind -> its surfaces, read while loading
static var scraps: Array[Prop] = []
static var cuts := PackedInt32Array()      # microseconds in the frame itself, per cut (for the tests)
static var works := PackedInt32Array()     # and beside it
var kind := "TinA"
var game: Game
var wide := .1
var stuff := "metal"
var thick := 0.0
var bars := false                          # stands in the way: people walk round it, and it is cover
var held := false
var hot := 0.0                             # seconds during which it still hurts whoever it meets
var last_v := Vector3.ZERO
var quiet := 0.0
var broken := false
var flung := false
var age := 0                               # how often it has been cut
var parts: Array = []                      # surfaces, for the next cut
var off := Vector3.ZERO                    # model space to body
var zoom := 1.0
var pics: Array = []                       # [group picture, number in it] while it stands untouched
var heap := -1
var body: Node3D                           # what you see
var room := Vector3(.1, .1, .1)            # size of the box round it
var flat := false                          # the ground may show a dark patch under it: number in the patches
var patch := -1
var rested := true                         # stands as solid as a wall, for people and for the path finder

static func make(k: String, at: Vector3, g: Game) -> Prop:
	var p := Prop.new()
	p.kind = k
	p.game = g
	p.position = at
	g.loose.add_child(p)
	return p

## A piece of furniture that waits for a touch. t: where the model's own zero point is.
static func stand(k: String, t: Transform3D, g: Game, pictures: Array) -> Prop:
	var p := Prop.new()
	p.kind = k
	p.game = g
	p.zoom = t.basis.get_scale().x
	p.pics = pictures
	var box: AABB = Dress._shelf(k)[k].get_aabb()
	p.off = box.get_center()
	p.transform = Transform3D(t.basis.orthonormalized(), t * p.off)
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	p.freeze = true
	g.loose.add_child(p)
	return p

## One half of something that was cut.
static func piece(from: Prop, q: Slicer.Piece) -> Prop:
	var p := Prop.new()
	p.kind = from.kind
	p.game = from.game
	p.zoom = from.zoom
	p.age = from.age + 1
	p.parts = q.parts
	p.off = q.box.get_center()
	p.room = q.box.size * p.zoom
	p.stuff = from.stuff
	p.thick = from.thick
	p.mass = maxf(.15, from.mass * q.share)
	p.body = Node3D.new()
	var big := p.room.length() > .55
	for m: ArrayMesh in [q.mesh, q.line]:
		if m == null: continue
		var g := MeshInstance3D.new()
		g.mesh = m
		g.layers = 16 if m == q.mesh else 8
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if big and m == q.mesh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = (36.0 if big else 20.0) if m == q.mesh else 14.0
		p.body.add_child(g)
	var c := CollisionShape3D.new()
	c.shape = ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for v in q.hull: pts.append((v - p.off) * p.zoom)
	c.shape.points = pts
	p.add_child(c)
	p.transform = (from.global_transform if from.is_inside_tree() else from.transform) * Transform3D(Basis.IDENTITY, (p.off - from.off) * from.zoom)
	return p

func _ready() -> void:
	game.props.append(self)
	collision_layer = 2
	collision_mask = 1 | 2 | 32
	if age == 0: _whole()
	else:
		_seat()
		wide = clampf((room.x + room.y + room.z - room[room.max_axis_index()] - room[room.min_axis_index()]) * .5, .04, .4)
		scraps.append(self)
	continuous_cd = mass < 2
	angular_damp = .8
	contact_monitor = true
	max_contacts_reported = 2
	body_entered.connect(_bump)
	physics_material_override = PhysicsMaterial.new()
	physics_material_override.friction = .7
	physics_material_override.bounce = .25 if mass < 2 and stuff != "wood" else .3 if stuff == "rubber" else .05
	sleeping_state_changed.connect(_slept)
	if freeze:
		if bars: collision_layer = 3
		set_physics_process(false)
	else: rested = false

func _whole() -> void:
	var c := CollisionShape3D.new()
	if STUFF.has(kind):
		var k: Array = STUFF[kind]
		mass = k[0] * zoom
		wide = k[1] * zoom
		stuff = k[2]
		thick = k[3]
		bars = k[4]
		room = Dress._shelf(kind)[kind].get_aabb().size * zoom
		if kind in ["Barrel", "Drum", "CanA", "CanB", "Bucket", "Can"]:
			c.shape = CylinderShape3D.new()
			c.shape.radius = minf(room.x, room.z) * .5
			c.shape.height = room.y * (.62 if kind == "Bucket" else 1.0)          # without its handle
			if kind == "Bucket": c.position.y = -room.y * .19
		elif kind == "Tyre":
			c.shape = CylinderShape3D.new()
			c.shape.radius = room.x * .5
			c.shape.height = room.z
			c.rotation.x = PI / 2
		else:
			c.shape = BoxShape3D.new()
			c.shape.size = room
	elif FOES.has(kind):
		_foes(c)
	else:
		var k: Array = KIND[kind]
		mass = k[0]
		wide = k[1]
		stuff = OWN[kind][0]
		thick = OWN[kind][1]
		body = Mats.pick(GEAR, kind) if kind != "Shield" else FoeParts.part(kind)
		room = Vector3(wide * 2, k[2], wide * 2)
		if kind == "Barrier":
			bars = true
			room = Vector3(2, 1.05, .3)
			off = Vector3(0, .525, 0)
			c.shape = BoxShape3D.new()
			c.shape.size = room
		elif kind == "Shield":                     # taken from a Bulwark
			var a := FoeParts.box(body)
			room = a.size
			off = a.get_center()
			c.shape = BoxShape3D.new()
			c.shape.size = room
		elif kind == "Crate":
			c.shape = BoxShape3D.new()
			c.shape.size = Vector3(.56, .56, .56)
		elif kind == "Plank":
			room = Vector3(.5, .03, .13)
			c.shape = BoxShape3D.new()
			c.shape.size = room
		else:
			c.shape = CylinderShape3D.new()
			c.shape.radius = k[1]
			c.shape.height = k[2]
		_seat()
		Lean.still(self)
	add_child(c)
	if not plans.has(kind): plan(kind, body)
	parts = plans[kind]

## A charge, a boiler door.
func _foes(c: CollisionShape3D) -> void:
	var k: Array = FOES[kind]
	mass = k[0]
	wide = k[1]
	stuff = k[3]
	body = load("res://scripts/foe_kit.gd").part(kind)
	room = Vector3(wide * 2, wide * 2, k[2]) if kind == "Charge" else Vector3(wide * 2, k[2], .08)
	c.shape = CylinderShape3D.new() if kind == "Charge" else BoxShape3D.new()
	if kind == "Charge":
		c.shape.radius = wide
		c.shape.height = k[2]
		c.rotation.x = PI / 2
	else: c.shape.size = room
	_seat()

func _seat() -> void:
	body.transform = Transform3D(Basis.from_scale(Vector3.ONE * zoom), -off * zoom)
	add_child(body)

## Reads a kind once, so no cut ever has to ask the graphics card.
static func plan(k: String, model: Node3D) -> void:
	var out: Array = []
	if STUFF.has(k):
		var s: Dictionary = Dress._shelf(k)
		for n: String in [k, k + "_line"]:
			if s.has(n): out.append_array(Slicer.read(s[n], n != k))
	else:
		for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
			if m.name == "Shade": continue
			var mats: Array = []
			for i in m.mesh.get_surface_count(): mats.append(m.get_active_material(i))
			out.append_array(Slicer.read(m.mesh, String(m.name).contains("_line"), mats))
	if k == "Lamp":
		for p: Dictionary in out:             # torn from its wire
			if p.mat == Mats.get_mat("glow_warm"): p.mat = Mats.get_mat("glass_dark")
	plans[k] = out
	for f: String in FACE:
		for i in 2: Mats.get_mat(FACE[f][i])

func _exit_tree() -> void:
	game.props.erase(self)
	scraps.erase(self)

# ---------------------------------------------------------------- from furniture to loose thing and back
## Leaves its place: gets its own picture, and whatever stands on it comes along.
func loosen() -> void:
	if held: return
	if freeze:
		freeze = false
		if pics.size() > 0: _own()
		if game.dress: game.dress.left(self)
	_free()
	sleeping = false
	set_physics_process(true)

## Not a wall any more.
func _free() -> void:
	if not rested: return
	rested = false
	collision_layer = 2
	if bars and game.dress: game.dress.stir()

func _own() -> void:
	body = Node3D.new()
	var s: Dictionary = Dress._shelf(kind)
	for q: Array in pics: q[0].multimesh.set_instance_transform(q[1], Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	for n: String in [kind, kind + "_line"]:
		if not s.has(n): continue
		var g := MeshInstance3D.new()
		g.mesh = s[n]
		if kind == "Lamp" and n == kind: g.set_surface_override_material(s[n].get_surface_count() - 1, Mats.get_mat("glass_dark"))
		g.layers = 16 if n == kind else 8
		if n != kind or room.length() < .4: g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		g.visibility_range_end = 48.0 if n == kind else 24.0
		body.add_child(g)
	_seat()
	pics = []
	reset_physics_interpolation()

func _slept() -> void:
	set_physics_process(not sleeping)
	if not sleeping:
		_free()
	elif bars and age == 0 and not held and not rested and game.dress: game.dress.settle(self)

## Lowest and highest point, roughly.
func bottom() -> float: return global_position.y - _half()
func _half() -> float:
	var b := global_basis
	return (absf(b.x.y) * room.x + absf(b.y.y) * room.y + absf(b.z.y) * room.z) * .5

# ---------------------------------------------------------------- what can happen to it
func push(impulse: Vector3) -> void:
	loosen()
	apply_central_impulse(impulse)

func take() -> void:
	loosen()
	held = true
	gravity_scale = 0
	set_physics_process(true)

func let_go() -> void:
	held = false
	gravity_scale = 1
	flung = true
	continuous_cd = true                     # this fast it would pass through a man or a door between two ticks

func shot(at: Vector3, dir: Vector3, power := 1.0) -> void:
	if has_meta("charge"): return get_meta("charge").shot()
	_noise(3.0)
	if mass > 25 and rested:                 # a bullet does not move a barrel
		if game.dress: game.dress.scar(at, -dir, Vector3.UP, .10, "hole")
		return
	loosen()
	apply_impulse(dir * minf(mass * 6, 9) * power + Vector3.UP * minf(mass, 6) * 1.2, at - global_position)
	if kind == "Bottle" or kind == "Crate" and age == 0: smash(dir)

## Something heavy ran into it: a thrown thing, a thrown man.
func struck(v: Vector3, weight: float) -> void:
	if broken or held: return
	loosen()
	var k := 1.5 * weight / (weight + mass)
	linear_velocity += v * k
	angular_velocity += Vector3.UP.cross(v) * .4 / maxf(room.y, .3)
	_noise(v.length() * 1.2)
	if v.length() * sqrt(weight / maxf(mass, 1)) > 7 and weight > 4: smash(v.normalized() * .6)

## The Fan goes through it: along the plane with this normal, through this point.
func cut(at: Vector3, normal: Vector3, dir: Vector3) -> void:
	if broken: return
	if has_meta("charge"): return get_meta("charge").batted(dir)
	var f: Array = FACE[stuff]
	if kind == "Bottle":
		smash(dir)
		return
	if kind == "Rat":
		Gore.hit(at, dir, .3)
		push((dir + Vector3.UP) * mass * 4)
		return
	Fx.burst(at, dir, 8 if stuff != "metal" else 12, Color(f[4]), 4.0, .8 if stuff != "metal" else .45, .5)
	if age > AGAIN or room[room.max_axis_index()] < LEAST or parts.is_empty() or normal.length() < .1:
		_noise(5)
		push((dir + Vector3.UP * .3) * mass * 6)
		return
	# one blow through a whole rubbish heap: the first few are cut, the rest fly
	if Engine.get_physics_frames() > blow_at + 12:
		blow_at = Engine.get_physics_frames()
		blow_n = 0
	blow_n += 1
	if blow_n > AT_ONCE:
		push((dir + Vector3.UP * .4) * minf(mass, 20) * 5)
		return
	Fx.play(f[2], global_position, -3 if mass > 3 else -8)
	_split(at, normal.normalized(), dir)

## Wood splinters, tin gets dented, glass flies to bits.
func smash(dir: Vector3) -> void:
	if broken: return
	if kind == "Bottle":
		broken = true
		game.player.lost(self)
		Fx.play("glass", global_position, -8)
		Fx.burst(global_position, dir, 12, Color("58b0b0"), 3)
		queue_free()
	elif kind == "Crate" and age == 0:
		broken = true
		game.player.lost(self)
		Fx.play("wood", global_position, -1)
		Fx.burst(global_position, dir, 10, Color("8a7488"), 4, 1.3)
		_planks.call_deferred("Plank", 5, dir)
		queue_free()
	elif stuff in ["wood", "card"] and age < 2 and room.length() > .45:
		Fx.play("wood" if stuff == "wood" else "rip", global_position, -1)
		Fx.burst(global_position, dir, 9, Color(FACE[stuff][4]), 4, 1.2)
		if kind == "Barrel" and age == 0: _planks.call_deferred("Stave", 3, dir)
		var side := dir.cross(Vector3.UP)
		_split(global_position, (side.normalized() if side.length() > .1 else Vector3.RIGHT).rotated(Vector3.UP, randf_range(-.6, .6)) + Vector3.UP * randf_range(-.7, .7), dir * .6)
	else: _noise(9)

func _planks(k: String, n: int, dir: Vector3) -> void:
	for i in n:
		var p := Prop.make(k, global_position + Vector3(randf_range(-.15, .15), i * .09 - .15, randf_range(-.15, .15)), game)
		if p.pics.is_empty() and p.body == null: p._own()
		p.rotation = Vector3(randf(), randf() * 6, randf())
		p.linear_velocity = dir * randf_range(1, 4.5) + Vector3(randf_range(-1, 1), randf_range(1, 2.5), randf_range(-1, 1))
		p.angular_velocity = Vector3(randf(), randf(), randf()) * 8
		scraps.append(p)

## The sum goes to a worker thread; the thing itself stays until its halves are ready, one or two frames later.
func _split(at: Vector3, normal: Vector3, dir: Vector3) -> void:
	broken = true
	game.player.lost(self)
	var was := linear_velocity
	loosen()
	held = false
	gravity_scale = 1
	normal = normal.normalized()
	if normal.y < 0: normal = -normal       # the upper piece gets the most of the blow
	var n := global_basis.orthonormalized().inverse() * normal
	# never a sliver: the cut runs through the middle two thirds of it
	var reach := (absf(n.x) * room.x + absf(n.y) * room.y + absf(n.z) * room.z) * .5
	var d := clampf(n.dot(global_basis.orthonormalized().inverse() * (at - global_position)), -reach * .62, reach * .62)
	var D := n.dot(off) + d / zoom
	var f: Array = FACE[stuff]
	var got: Array = [[], 0]
	var src := parts
	var t := thick / zoom
	var cap := Mats.get_mat(f[0])
	var inside := Mats.get_mat(f[1])
	var job := WorkerThreadPool.add_task(func() -> void:
		var tick := Time.get_ticks_usec()
		got[0] = Slicer.slice(src, n, D, t, cap, inside)
		got[1] = Time.get_ticks_usec() - tick, true)
	await finish(job, get_tree(), game.auto)
	while turn == Engine.get_physics_frames() and is_inside_tree(): await get_tree().physics_frame
	if not is_inside_tree(): return
	turn = Engine.get_physics_frames()
	works.append(got[1])
	var tick := Time.get_ticks_usec()
	var all: Array = got[0]
	if all.size() < 2:                        # the plane missed: no harm done
		broken = false
		push((dir + Vector3.UP * .3) * mass * 4)
		return
	var c := global_position
	var mid := global_basis.orthonormalized() * n * d + c
	var kick := 1.0 / (1.0 + mass * .008)
	for q: Slicer.Piece in all:
		var p := Prop.piece(self, q)
		game.loose.add_child(p)
		var way := signf(normal.dot(p.global_position - mid))
		# side by side they fall away from each other; one on top of the other slides off along the blow
		var flat := Vector3(normal.x, 0, normal.z)
		p.linear_velocity = was * .7 + (flat * way * 2.3 + dir * (lerpf(1.8, 3.4, absf(normal.y)) if way > 0 else .5) + Vector3.UP * (lerpf(1.0, 1.9, absf(normal.y)) if way > 0 else .3)) * kick
		p.angular_velocity = (Vector3.UP.cross(flat) * way * 2.6 + Vector3.UP.cross(dir) * (1.3 if way > 0 else .2) + Vector3(randfn(0, .4), randfn(0, .5), randfn(0, .4))) * kick
		p.quiet = .15
	if game.dress: game.dress.stir()
	queue_free()
	cuts.append(Time.get_ticks_usec() - tick)

# ---------------------------------------------------------------- flight
## How fast the limb can throw it: a tin like a stone, a clock like a man.
static func pace(m: float) -> float: return 30.0 if m < 4 else 30.0 * pow(4.0 / m, .17)

func _physics_process(d: float) -> void:
	if flung:
		flung = false
		linear_velocity = linear_velocity.limit_length(pace(mass) + 1)
		if mass > 12: angular_velocity *= .5
	if kind == "Shield" and age == 0 and (held or hot > 0): _steer(d)
	last_v = linear_velocity
	hot = maxf(0, hot - d)
	quiet = maxf(0, quiet - d)
	if hot > 0 and not held and last_v.length() > 5:
		for l in game.street.lamps:
			if l.alive and l.head.global_position.distance_to(global_position) < .6 + wide * .5: l.smash(last_v.normalized())
		for e in game.men:
			var c := e.middle()
			if Geometry3D.get_closest_point_to_segment(c, global_position - last_v * d, global_position).distance_to(c) < .65 + wide * .5:
				e.hurt(clampf((18.0 + mass * 4.6) * last_v.length() / 13.0, 20, 170), last_v.normalized(), global_position, "prop")
				if mass < 30: hot = 0            # a barrel rolls on to the next one
				if stuff in ["wood", "card"]: smash(last_v.normalized())
				return

## A Bulwark's shield: held up like a door before you (it stops their bullets), thrown it lies flat and spins like a plate.
func _steer(d: float) -> void:
	var front := -global_basis.z
	var to := Vector3.UP if not held else Basis(Vector3.UP, game.player.yaw) * Vector3(.18, 0, -1).normalized()
	var w := front.cross(to) * (9.0 if held else 13.0)
	if front.dot(to) < -.98: w = global_basis.y * 6
	if held: w += global_basis.y.cross(Vector3.UP) * 9
	else: w += Vector3.UP * 11
	angular_velocity = angular_velocity.lerp(w, 1 - exp(-14 * d))

func _bump(b: Node) -> void:
	var v := last_v.length()
	if v > 1.2: _noise(v)
	if held: return
	if b is Prop and (b.freeze or b.rested) and v * mass > 3: b.struck(last_v, mass)
	elif v > 3.5 and b is StaticBody3D:
		if b.has_meta("fixed"): b.get_meta("fixed").struck(global_position, last_v, mass)
		elif game.dress: game.dress.struck(b, global_position, last_v, mass)
	if v > 7 and hot > 0: smash(last_v.normalized() * .4)

func _noise(v: float) -> void:
	if quiet > 0 or game.time < 1.0: return
	quiet = .12
	var s: String = FACE[stuff][3]
	if s == "tin": s = "tin%d" % (randi() % 2) if mass < 5 else "clang"
	Fx.play(s, global_position, clampf(-24 + v * 2.2 + minf(mass, 20) * .2, -24, -4), .15)

## Waits for work beside the game. The automatic player always waits equally long, so the same number gives the same run.
static func finish(job: int, tree: SceneTree, exact: bool) -> void:
	if exact:
		for i in 3: await tree.physics_frame
	else:
		while not WorkerThreadPool.is_task_completed(job): await tree.physics_frame
	WorkerThreadPool.wait_for_task_completion(job)

## Pieces out of sight go when there are too many. Called now and then by the street.
static func sweep(cam: Camera3D) -> void:
	if scraps.size() <= KEEP: return
	var over := scraps.size() - KEEP
	for p: Prop in scraps.duplicate():
		if over <= 0: return
		if p.held or p.broken: continue
		if not cam.is_position_in_frustum(p.global_position) or p.global_position.distance_to(cam.global_position) > 22 or scraps.size() > KEEP * 2:
			game_lost(p)
			p.queue_free()
			scraps.erase(p)
			over -= 1

static func game_lost(p: Prop) -> void: p.game.player.lost(p)
