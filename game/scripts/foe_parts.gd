class_name FoeParts
## What Noonday's special men carry: parts from assets/foe_gear.glb, or plain stand-ins while that file (or a name in it) is missing.
const FILE := "res://assets/foe_gear.glb"
static var names := {}
static var made := {}

static func has(n: String) -> bool:
	if names.is_empty():
		names[""] = true
		if ResourceLoader.exists(FILE):
			var s: Node = load(FILE).instantiate()
			for m in s.find_children("*", "MeshInstance3D", true, false): names[String(m.name)] = true
			s.free()
	return names.has(n)

## A part with its outline. The grip is its zero point, -Z its long way, +Y its top.
static func part(n: String) -> Node3D:
	if has(n): return Mats.pick(load(FILE), n)
	var out := Node3D.new()
	out.name = n
	var m := MeshInstance3D.new()
	m.name = n
	if not made.has(n): made[n] = _plain(n)
	m.mesh = made[n]
	out.add_child(m)
	Mats.apply(out)
	return out

## Everything the part fills, seen from its grip.
static func box(p: Node3D) -> AABB:
	var a := AABB()
	for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
		if String(m.name).contains("_line") or m.is_queued_for_deletion(): continue
		a = m.mesh.get_aabb() if a.size == Vector3.ZERO else a.merge(m.mesh.get_aabb())
	return a

static func tell(p: Node3D, what: String, v: float) -> void:
	for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false): m.set_instance_shader_parameter(what, v)

## Hangs a part across the palm: its long way along the thumb (body.gun_top), its back against the fingers' way (body.gun_dir).
static func in_hand(e: Clockman, p: Node3D) -> BoneAttachment3D:
	var a := BoneAttachment3D.new()
	a.bone_name = "handR"
	e.sk.add_child(a)
	var i: Basis = (e.body.grip.handR * e.body.turn[e.body.id.handR]).inverse()
	p.transform = Transform3D(i * Basis(Vector3.RIGHT, Vector3.DOWN, Vector3.FORWARD), i * Vector3(-.02, .085, 0))
	a.add_child(p)
	return a

## The gunmen's carbine is not his: only the stand-in bodies have one.
static func no_gun(e: Clockman) -> void:
	for m in e.meshes.duplicate():
		if m.name == "OwnGun":
			e.meshes.erase(m)
			m.queue_free()

## A thing a man lets go of: falls, lies, and is cleared away when nobody looks.
## Are you in the way of a straight blow of his? wide: metres to either side of the line he faces along.
static func before(e: Clockman, wide: float) -> bool:
	var v := e.player.global_position - e.global_position
	v.y = 0
	return v.dot(e.forward()) > 0 and absf(v.cross(e.forward()).y) < wide

class Loose extends RigidBody3D:
	var g: Game
	var t := 0.0
	var calm := 0.0
	func _ready() -> void: body_entered.connect(_knock)
	func _knock(_b: Node) -> void:
		if t > .05 and linear_velocity.length() > .8 and g.time > 1:
			Fx.play("clang" if mass > 8 else "tin%d" % (randi() % 2), global_position, clampf(-20 + linear_velocity.length() * 2.5, -20, -6), .12)
	func _physics_process(d: float) -> void:
		t += d
		if not freeze:                         # once it lies it lies: a body on top of it would keep both awake for ever
			calm = calm + d if linear_velocity.length() < .25 and angular_velocity.length() < .8 else 0.0
			if calm > .8 and t > 2: freeze = true
		if t > 30:
			t = 28
			if not g.player.cam.is_position_in_frustum(global_position): queue_free()

static func drop(p: Node3D, kg: float, v: Vector3, spin: Vector3, g: Game) -> Loose:
	var b := Loose.new()
	b.g = g
	var a := box(p)
	var t := p.global_transform.orthonormalized()
	b.mass = kg
	b.collision_layer = 2
	b.collision_mask = 1 | 2
	b.contact_monitor = true
	b.max_contacts_reported = 1
	b.continuous_cd = true
	b.angular_damp = .6
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	c.shape.size = a.size.max(Vector3.ONE * .05)
	b.add_child(c)
	b.transform = t * Transform3D(Basis.IDENTITY, a.get_center())
	g.loose.add_child(b)
	if p.get_parent(): p.get_parent().remove_child(p)
	b.add_child(p)
	p.transform = Transform3D(Basis.IDENTITY, -a.get_center())
	b.linear_velocity = v
	b.angular_velocity = spin
	b.reset_physics_interpolation()
	return b

# ---------------------------------------------------------------- stand-ins
static func _plain(n: String) -> ArrayMesh:
	match n:
		"Shield": return _weld([[_b(.70, 1.32, .035), Vector3(0, -.10, 0), "steel_dull"], [_b(.74, .07, .06), Vector3(0, .55, 0), "iron_dark"], [_b(.74, .07, .06), Vector3(0, -.75, 0), "iron_dark"], [_b(.40, .06, .05), Vector3(0, .40, -.01), "slit"], [_c(.17, .03), Vector3(0, .05, -.03), "sun", Vector3(PI / 2, 0, 0)], [_b(.05, .30, .06), Vector3(0, 0, .06), "iron_dark"]])
		"Pole": return _weld([[_c(.021, 2.45), Vector3(0, 0, -.72), "hivis", Vector3(PI / 2, 0, 0)], [_c(.030, .30), Vector3(0, 0, -1.80), "iron_dark", Vector3(PI / 2, 0, 0)], [_b(.03, .03, .22), Vector3(0, .0, -2.04), "steel_edge"], [_b(.03, .20, .03), Vector3(0, -.09, -2.13), "steel_edge"], [_b(.025, .03, .13), Vector3(0, -.18, -2.07), "steel_edge"]])
		"GlazierLamp": return _weld([[_b(.40, .36, .22), Vector3(0, 0, -.02), "iron_dark"], [_b(.44, .40, .05), Vector3(0, 0, -.14), "amber_paint"], [_b(.35, .31, .02), Vector3(0, 0, -.165), "glow_lamp"], [_b(.24, .04, .05), Vector3(0, .24, 0), "iron_dark"]])
		"GlazierPack": return _weld([[_b(.34, .44, .16), Vector3(0, 0, .08), "white_paint"], [_b(.36, .06, .18), Vector3(0, .12, .08), "amber_paint"]])
		"Club": return _weld([[_c(.022, .62), Vector3(0, 0, -.22), "leather", Vector3(PI / 2, 0, 0)], [_c(.036, .24), Vector3(0, 0, -.42), "iron_dark", Vector3(PI / 2, 0, 0)]])
	return _weld([[_b(.1, .1, .3), Vector3.ZERO, "iron_dark"]])

static func _b(x: float, y: float, z: float) -> Mesh:
	var m := BoxMesh.new()
	m.size = Vector3(x, y, z)
	return m
static func _c(r: float, h: float) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = r
	m.bottom_radius = r
	m.height = h
	m.radial_segments = 12
	m.rings = 0
	return m
static func _weld(all: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	for q: Array in all:
		var s := SurfaceTool.new()
		s.append_from(q[0], 0, Transform3D(Basis.from_euler(q[3] if q.size() > 3 else Vector3.ZERO), q[1]))
		s.commit(out)
		var m := StandardMaterial3D.new()
		m.resource_name = q[2]
		out.surface_set_material(out.get_surface_count() - 1, m)
	return out
