extends RefCounted
## Loose parts of the other kinds (assets/foe_gear.glb), with plain stand-ins while that file or a part of it is missing,
## and small shared effects. Grip at the origin, long axis -Z, top +Y.
const FILE := "res://assets/foe_gear.glb"
const LOOSE := ["Charge", "BoilerDoor"]     # those that are also a Prop
static var names: Array[String] = []
static var asked := false
static var soft: GradientTexture2D
static var hard: GradientTexture2D

static func has(n: String) -> bool:
	if not asked:
		asked = true
		if ResourceLoader.exists(FILE):
			var s: Node = load(FILE).instantiate()
			for m in s.find_children("*", "MeshInstance3D", true, false): names.append(String(m.name))
			s.free()
	return n in names

static func part(n: String) -> Node3D:
	if has(n): return Mats.pick(load(FILE), n)
	var o := Node3D.new()
	o.name = n
	match n:
		"Charge":
			_box(o, Vector3(.09, .09, .16), Vector3.ZERO, "hazard")
			_box(o, Vector3(.012, .012, .06), Vector3(0, 0, -.10), "wire")
		"Belt":
			for i in 7:
				var a := (i - 3) * .52
				_tube(o, .032, .19, Vector3(sin(a) * .23, 0, -cos(a) * .19), "hazard" if i % 2 else "strap_man")
		"Blade":
			_box(o, Vector3(.028, .05, .16), Vector3(0, 0, -.01), "iron_dark")
			_box(o, Vector3(.008, .055, .46), Vector3(0, 0, -.31), "steel_edge")
		"Key":
			_box(o, Vector3(.03, .03, .16), Vector3(0, 0, .08), "brass")
			_box(o, Vector3(.30, .12, .022), Vector3(0, 0, .17), "brass_hi")
		"BoilerDoor":
			_box(o, Vector3(.32, .27, .035), Vector3.ZERO, "iron_dark")
			for i in 4: _box(o, Vector3(.24, .024, .05), Vector3(0, -.08 + i * .053, 0), "glow_ember")
		"Fire":                                    # the mouth of the boiler: an iron box, coals, bars
			_box(o, Vector3(.38, .33, .16), Vector3(0, 0, .06), "iron_dark")
			_box(o, Vector3(.29, .24, .02), Vector3(0, 0, -.022), "glow_ember")
			for i in 5: _box(o, Vector3(.016, .25, .02), Vector3(-.112 + i * .056, 0, -.036), "iron_dark")
		"Pistol":
			_box(o, Vector3(.034, .13, .05), Vector3(0, -.03, .0), "grip")
			_box(o, Vector3(.045, .07, .17), Vector3(0, .055, -.06), "gunmetal")
			_box(o, Vector3(.028, .034, .22), Vector3(0, .075, -.25), "steel_dull")
		"Cane":
			_box(o, Vector3(.05, .05, .14), Vector3(0, 0, .06), "brass_hi")
			_box(o, Vector3(.028, .028, .90), Vector3(0, 0, -.42), "lacquer")
		"Whistle": _box(o, Vector3(.025, .03, .05), Vector3.ZERO, "brass_hi")
		"ShoulderLamp":
			_box(o, Vector3(.09, .08, .20), Vector3.ZERO, "iron_dark")
			_box(o, Vector3(.07, .06, .03), Vector3(0, 0, -.11), "glow_lamp")
	return o

static func _mesh(o: Node3D, m: Mesh, at: Vector3, mat: String) -> void:
	var g := MeshInstance3D.new()
	g.mesh = m
	g.position = at
	g.material_override = Mats.get_mat(mat)
	o.add_child(g)

static func _box(o: Node3D, s: Vector3, at: Vector3, mat: String) -> void:
	var m := BoxMesh.new()
	m.size = s
	_mesh(o, m, at, mat)

static func _tube(o: Node3D, r: float, h: float, at: Vector3, mat: String) -> void:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 1
	_mesh(o, m, at, mat)

## The box round everything in it, in its own space.
static func room(o: Node3D) -> AABB:
	var out := AABB()
	for m: MeshInstance3D in o.find_children("*", "MeshInstance3D", true, false):
		var b := m.transform * m.get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out

## Soft white clouds that rise. All in one draw call, nothing for the processor.
static func steam(n: int, size := .5, speed := 1.2, life := 1.1, once := false) -> GPUParticles3D:
	if soft == null:
		soft = GradientTexture2D.new()
		soft.width = 64
		soft.height = 64
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(.5, .5)
		soft.fill_to = Vector2(1, .5)
		soft.gradient = Gradient.new()
		soft.gradient.colors = PackedColorArray([Color(1, 1, 1, .9), Color(1, 1, 1, .35), Color(1, 1, 1, 0)])
		soft.gradient.offsets = PackedFloat32Array([0, .5, 1])
	var p := GPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.one_shot = once
	p.explosiveness = .85 if once else 0.0
	p.fixed_fps = 30
	p.visibility_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 5, 4))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.layers = 4
	var m := ParticleProcessMaterial.new()
	m.direction = Vector3.UP
	m.spread = 24
	m.initial_velocity_min = speed * .5
	m.initial_velocity_max = speed * 1.2
	m.gravity = Vector3(.2, .5, 0)
	m.damping_min = .6
	m.damping_max = 1.4
	m.angle_min = -180
	m.angle_max = 180
	m.scale_min = .5
	m.scale_max = 1.1
	var grow := Curve.new()
	grow.add_point(Vector2(0, .3))
	grow.add_point(Vector2(1, 1))
	var ct := CurveTexture.new()
	ct.curve = grow
	m.scale_curve = ct
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(.74, .78, .86, .0), Color(.66, .72, .84, .34), Color(.42, .50, .68, 0)])
	g.offsets = PackedFloat32Array([0, .14, 1])
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var w := StandardMaterial3D.new()
	w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w.vertex_color_use_as_albedo = true
	w.albedo_texture = soft
	w.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	w.billboard_keep_scale = true
	q.material = w
	p.draw_pass_1 = q
	return p

## One cloud that goes away by itself.
static func puff(at: Vector3, n: int, size := .9, speed := 2.0, on: Node = null) -> void:
	var p := steam(n, size, speed, 1.3, true)
	(on if on else Fx.me).add_child(p)
	p.global_position = at
	p.emitting = true
	p.get_tree().create_timer(2.2, false).timeout.connect(p.queue_free)

## Sparks or dust that run outwards over the ground.
static func ring(at: Vector3, n: int, col: Color, speed: float, size := 1.0, life := .5) -> void:
	for i in n:
		var a := TAU * i / n
		Fx.burst(at + Vector3(cos(a), 0, sin(a)) * .12 + Vector3.UP * .05, Vector3(cos(a), .12, sin(a)) * 2.2, 1, col, speed * .5, size, life)

## A burning point you see from the other end of the street: a small soft star, no light of its own.
static func star(size: float, col: String) -> MeshInstance3D:
	if hard == null:                           # a tight core and a long faint tail, as a lens sees a flame
		hard = GradientTexture2D.new()
		hard.width = 128
		hard.height = 128
		hard.fill = GradientTexture2D.FILL_RADIAL
		hard.fill_from = Vector2(.5, .5)
		hard.fill_to = Vector2(1, .5)
		hard.gradient = Gradient.new()
		var at := PackedFloat32Array()
		var c := PackedColorArray()
		for i in 13:
			var x := i / 12.0
			at.append(x)
			c.append(Color(1, 1, 1, (exp(-x * 7.5) * .92 + .08 * (1 - x)) * (1 - x * x)))
		hard.gradient.offsets = at
		hard.gradient.colors = c
	var g := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	var w := StandardMaterial3D.new()
	w.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	w.albedo_color = Color(col) * 1.6
	w.albedo_texture = hard
	w.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	w.billboard_keep_scale = true
	q.material = w
	g.mesh = q
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g

## A ball of fire that swells and is gone.
static func fire(at: Vector3, size: float, col: String, life: float) -> void:
	var g := star(size, col)
	Fx.me.add_child(g)
	g.global_position = at
	g.scale = Vector3.ONE * .35
	var w: StandardMaterial3D = (g.mesh as QuadMesh).material
	var t := g.create_tween()
	t.tween_property(g, "scale", Vector3.ONE, life * .35).set_ease(Tween.EASE_OUT)
	t.tween_property(w, "albedo_color", Color(0, 0, 0), life * .65)
	t.tween_callback(g.queue_free)

static func lamp(col: String, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = Color(col)
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 32
	l.distance_fade_length = 8
	return l

## A sound that hangs on somebody.
static func voice(n: String, db: float, on: Node3D, loops := false) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.stream = Fx.stream(n)
	a.volume_db = db
	a.max_distance = 40
	a.unit_size = 6
	if loops: a.finished.connect(a.play)
	on.add_child(a)
	return a
